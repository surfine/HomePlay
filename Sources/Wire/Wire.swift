// wire 编码与 WebSocket 服务器（和 WindowShade WS2CarPlayReceiverWire 对齐）。
import Foundation
import Network
import CoreMedia

// MARK: - wire 编码（和 WS2CarPlayReceiverWire 对齐，全部小端）

package enum Wire {
    // [1][streamType][codec=1][width u32][height u32][avcC...]，记录从偏移 11 起。
    /// codec: 1 = H.264（avcC）、2 = HEVC（自家參數集包：count u8 + 每個 len u16 + NAL）
    package static func videoConfig(width: Int, height: Int, avcC: Data, streamType: UInt8 = 0, codec: UInt8 = 1) -> Data {
        var d = Data([1, streamType, codec])
        d.append(u32(width)); d.append(u32(height)); d.append(avcC)
        return d
    }
    // [2][streamType][flags bit0=keyframe][pts u64][Annex B NAL 序列]
    package static func videoFrame(annexB: Data, keyframe: Bool, ptsMicros: UInt64, streamType: UInt8 = 0) -> Data {
        var d = Data([2, streamType, keyframe ? 1 : 0])
        d.append(u64(ptsMicros)); d.append(annexB)
        return d
    }
    package static func helloJSON(name: String, width: Int, height: Int) -> String {
        #"{"type":"hello","message":"\#(name)","sessionActive":true,"width":\#(width),"height":\#(height)}"#
    }
    package static func u32(_ v: Int) -> Data {
        let x = UInt32(truncatingIfNeeded: v)
        return Data([UInt8(x & 0xff), UInt8((x >> 8) & 0xff), UInt8((x >> 16) & 0xff), UInt8((x >> 24) & 0xff)])
    }
    package static func u64(_ v: UInt64) -> Data {
        var d = Data(); for i in 0..<8 { d.append(UInt8((v >> (8 * i)) & 0xff)) }; return d
    }
}

// AVCC（4 字节大端长度前缀）→ Annex B（00 00 00 01 起始码）。
package func avccToAnnexB(_ avcc: Data) -> Data {
    var out = Data()
    // 每个 NAL 多 4 字节起始码；先按上限预留，避免逐段 append 反复扩容。
    out.reserveCapacity(avcc.count + 16)
    var i = 0
    let bytes = [UInt8](avcc)
    while i + 4 <= bytes.count {
        let len = Int(bytes[i]) << 24 | Int(bytes[i+1]) << 16 | Int(bytes[i+2]) << 8 | Int(bytes[i+3])
        i += 4
        guard len > 0, i + len <= bytes.count else { break }
        out.append(contentsOf: [0, 0, 0, 1])
        out.append(contentsOf: bytes[i..<(i+len)])
        i += len
    }
    return out
}

// 从 CMFormatDescription 取出 avcC 原子。
package func avcCRecord(from fmt: CMFormatDescription) -> Data? {
    guard let atoms = CMFormatDescriptionGetExtension(
        fmt, extensionKey: kCMFormatDescriptionExtension_SampleDescriptionExtensionAtoms) as? [String: Any],
        let avcC = atoms["avcC"] as? Data else { return nil }
    return avcC
}

// MARK: - WebSocket 服务器（Network.framework，无第三方依赖）

package final class WSServer {
    /// 監聽器失效（睡眠喚醒、網路介面變動等）時會整個換新的，所以是 var；只在 queue 上換
    private var listener: NWListener
    private let port: UInt16
    /// 監聽器重建的退避秒數（成功就歸零）
    private var rebuildDelay: Double = 0
    private let queue = DispatchQueue(label: "ws.server")
    /// 只在 queue 上读写：listener / 连接的回调本来就在这条队列上跑。
    private var conns: [NWConnection] = []
    /// 每条连接还有多少帧没被底层收掉。只在 queue 上读写。
    private var inflight: [ObjectIdentifier: Int] = [:]
    /// 每条就绪连接的保活 ping 计时器（drop 时取消）。只在 queue 上读写。
    private var pingers: [ObjectIdentifier: DispatchSourceTimer] = [:]
    /// 一条连接压在路上的帧数上限。接收端卡死时 NWConnection 会无限长发送缓冲，
    /// 到这里就认定这条路已经没救：断掉，让桌宠重连重新拿关键帧。
    private let maxInflight = 60
    /// 已就绪连接。broadcast 在别的线程上被调用、看不到 conns，所以单独用锁维护。
    private let countLock = NSLock()
    private var readyIDs: Set<ObjectIdentifier> = []   // 由 countLock 保护
    package var onConnect: ((NWConnection) -> Void)?
    package var onText: ((String) -> Void)?
    /// 監聽器狀態（就緒、失效、重建）給呼叫端寫日誌
    package var onListenerEvent: ((String) -> Void)?

    package init(port: UInt16) throws {
        self.port = port
        listener = try Self.makeListener(port)
    }

    private static func makeListener(_ port: UInt16) throws -> NWListener {
        let params = NWParameters.tcp
        let ws = NWProtocolWebSocket.Options()
        ws.autoReplyPing = true
        params.defaultProtocolStack.applicationProtocols.insert(ws, at: 0)
        return try NWListener(using: params, on: NWEndpoint.Port(rawValue: port)!)
    }

    /// 2026-11-07 真機：監聽器在長時間執行後失效、沒人接手，行程還活著卻不再聽 8788——
    /// 桌寵連不上、一直另起接收端（新的佔不到 17000 又退出）。失效就關掉舊的、退避後換一個新的。
    private static func nextRebuildDelay(_ d: Double) -> Double { d == 0 ? 1 : min(30, d * 2) }

    package func start() {
        attach(listener)
        listener.start(queue: queue)
    }

    /// 只在 queue 上呼叫（start 時 listener 尚未開始，也安全）
    private func attach(_ l: NWListener) {
        l.stateUpdateHandler = { [weak self, weak l] state in
            guard let self, let l, l === self.listener else { return }
            switch state {
            case .ready:
                if self.rebuildDelay > 0 { self.onListenerEvent?("WebSocket 監聽器已恢復（埠 \(self.port)）") }
                self.rebuildDelay = 0
            case .failed(let err):
                self.rebuildDelay = Self.nextRebuildDelay(self.rebuildDelay)
                self.onListenerEvent?("WebSocket 監聽器失效（\(err)），\(Int(self.rebuildDelay)) 秒後重建")
                l.cancel()
                self.queue.asyncAfter(deadline: .now() + self.rebuildDelay) { [weak self] in self?.rebuild() }
            default:
                break
            }
        }
        l.newConnectionHandler = { [weak self] conn in
            guard let self else { return }
            self.conns.append(conn)
            conn.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    self.countLock.lock()
                    self.readyIDs.insert(ObjectIdentifier(conn))
                    self.countLock.unlock()
                    self.onConnect?(conn)
                    self.receive(conn)
                    self.startPinger(conn)
                case .failed, .cancelled:
                    self.drop(conn)
                default:
                    break
                }
            }
            conn.start(queue: self.queue)
        }
    }

    /// 在 queue 上：換一個新的監聽器（建不起來就照退避再試）
    private func rebuild() {
        do {
            let l = try Self.makeListener(port)
            listener = l
            attach(l)
            l.start(queue: queue)
        } catch {
            rebuildDelay = Self.nextRebuildDelay(rebuildDelay)
            onListenerEvent?("WebSocket 監聽器重建失敗（\(error)），\(Int(rebuildDelay)) 秒後再試")
            queue.asyncAfter(deadline: .now() + rebuildDelay) { [weak self] in self?.rebuild() }
        }
    }

    /// 自檢：退避序列 1、2、4…最多 30 秒
    package static func rebuildDelays(_ n: Int) -> [Double] {
        var d = 0.0; return (0..<n).map { _ in d = nextRebuildDelay(d); return d }
    }

    /// 每 5 秒对就绪连接发一个 WS ping：对端没有正常关闭就消失时（FIN 后有时不报错、只静默），
    /// 会在发送上暴露并被摘掉，不然 hasClients 一直算它「还有人看」。
    private func startPinger(_ conn: NWConnection) {
        let id = ObjectIdentifier(conn)
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + 5, repeating: 5)
        timer.setEventHandler { [weak self, weak conn] in
            guard let self, let conn else { return }
            let md = NWProtocolWebSocket.Metadata(opcode: .ping)
            let ctx = NWConnection.ContentContext(identifier: "ping", metadata: [md])
            conn.send(content: nil, contentContext: ctx, isComplete: true, completion: .contentProcessed { [weak self] error in
                if error != nil { self?.drop(conn); conn.cancel() }
            })
        }
        timer.resume()
        pingers[id] = timer
    }

    private func drop(_ conn: NWConnection) {
        conns.removeAll { $0 === conn }
        pingers.removeValue(forKey: ObjectIdentifier(conn))?.cancel()
        inflight[ObjectIdentifier(conn)] = nil
        countLock.lock()
        readyIDs.remove(ObjectIdentifier(conn))
        countLock.unlock()
    }

    private func receive(_ conn: NWConnection) {
        conn.receiveMessage { [weak self] data, ctx, _, error in
            guard let self else { return }
            if let data, !data.isEmpty,
               let md = ctx?.protocolMetadata(definition: NWProtocolWebSocket.definition) as? NWProtocolWebSocket.Metadata,
               md.opcode == .text, let s = String(data: data, encoding: .utf8) {
                self.onText?(s)
            }
            // 对端走了：带 error，或干净关闭（FIN）只给一次无数据的完成。摘掉连接，hasClients 才不会一直算着它。
            if error != nil || (data == nil && ctx == nil) {
                self.drop(conn)
                conn.cancel()
                return
            }
            if conn.state == .ready { self.receive(conn) }
        }
    }

    package func sendText(_ s: String, to conn: NWConnection) {
        let md = NWProtocolWebSocket.Metadata(opcode: .text)
        let ctx = NWConnection.ContentContext(identifier: "text", metadata: [md])
        conn.send(content: s.data(using: .utf8), contentContext: ctx, isComplete: true, completion: .contentProcessed { _ in })
    }

    package func broadcastText(_ s: String) {
        guard let data = s.data(using: .utf8) else { return }
        queue.async { [weak self] in self?.sendLocked(data, opcode: .text) }
    }

    package func broadcastBinary(_ data: Data) {
        queue.async { [weak self] in self?.sendLocked(data, opcode: .binary) }
    }

    package func sendBinary(_ data: Data, to conn: NWConnection) {
        let md = NWProtocolWebSocket.Metadata(opcode: .binary)
        let ctx = NWConnection.ContentContext(identifier: "bin", metadata: [md])
        conn.send(content: data, contentContext: ctx, isComplete: true, completion: .contentProcessed { _ in })
    }

    /// 必须在 queue 上调用。`inflight` 的加减也都在这条队列上，不需要额外加锁。
    private func sendLocked(_ payload: Data, opcode: NWProtocolWebSocket.Opcode) {
        guard !conns.isEmpty else { return }
        let md = NWProtocolWebSocket.Metadata(opcode: opcode)
        let ctx = NWConnection.ContentContext(identifier: opcode == .text ? "text" : "bin", metadata: [md])
        for conn in conns where conn.state == .ready {
            let id = ObjectIdentifier(conn)
            let pending = inflight[id] ?? 0
            if pending >= maxInflight {
                inflight[id] = nil
                conn.cancel()
                continue
            }
            inflight[id] = pending + 1
            conn.send(content: payload, contentContext: ctx, isComplete: true,
                      completion: .contentProcessed { [weak self] _ in
                guard let self else { return }
                let cur = self.inflight[id] ?? 0
                if cur <= 1 { self.inflight[id] = nil } else { self.inflight[id] = cur - 1 }
            })
        }
    }

    package var hasClients: Bool {
        countLock.lock(); defer { countLock.unlock() }
        return !readyIDs.isEmpty
    }
}

