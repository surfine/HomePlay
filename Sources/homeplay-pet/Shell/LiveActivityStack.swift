// 2.0 P03：頂端的即時動態藥丸＝我們的 Dynamic Island（HIG Live Activities；Chan「Design dynamic Live Activities」WWDC23 7:40 起）。
// 2026-11-12：外殼畫面待機時頂端只有把手（Shell/HomeHandle.swift）；有活動時藥丸才出現，而且不帶眼睛（docs/plans/capsule.md）。
// 2026-11-13：藥丸貼合內容——寬度跟著內容走，圖示和文字靠在一起，中間不再留原本眼睛的位置；兩個以上的動態也一樣。
// 位置（上緣 Shell.pillTop）與高度不變。CarPlay 會話在背景時也是一則動態（一顆車子圖示的小藥丸，點它回 CarPlay），不再掛綠色角標。
//
// 三種呈現：
//   compact：只有一個活動。leading（圖示）緊接 trailing（要看的那個值），整顆置中，高 54，寬度剛好包住內容；
//            只有圖示的（CarPlay）就是一顆圓。也因此不會壓到主畫面左上的問候語。
//   minimal：兩到三個活動。第一個在中間，其餘是分離的小藥丸，右一個、左一個；每顆都是圓形（內容寬就變橢圓）；
//            每一個仍然顯示資訊（計時器的環、音樂的音量條、通話的秒數），不退回只有 logo。
//   expanded：按住藥丸（或小藥丸）展開成大卡：leading／trailing 留在原本的左右兩側（相對位置不變），
//            下面放標題與動作（計時器 +1 分鐘／停止、音樂上一首／播放／下一首、通話掛斷、訊息回覆）；
//            高度照內容（沒有動作的 ClioTalk 比較矮），上緣就是藥丸上緣，不留「額頭」。
// 藥丸材質跟著年代（我們刻意保留的例外，HIG 的島是不透明黑）：純黑年代是黑，玻璃／黑透年代是深色玻璃；
// 外圈一道跟活動主色一致的 key line。大卡裡的按鈕用填色，不再上一層玻璃。
// 夜間（spec4 #3）：主畫面上整顆藥丸跟著轉紅；錶面的大膠囊只把眼睛那一段貼回原樣（LiveActivityStack.faceKeep）。
// 點：compact／minimal／大卡空白處＝打開 App 到那件事（訊息到那串對話、計時器到那一組）；按住＝展開；點大卡外面或 Esc＝收回。
// 活動超過 8 小時就不再顯示；設定 › 通用 › 即時動態 可以每個 App 關掉，訊息另有「顯示預覽」。
// 快照：--live-activity timer,music,call,message,cliotalk（逗號分隔，可多個）；--live-activity-expanded <同上其一>。

import AppKit
import SwiftUI

enum LiveActivityStack {
    // MARK: 規則（純邏輯，--selftest 直接驗）

    /// HIG：島上最多三個（一個接著、其他分離）
    static let maxShown = 3
    /// HIG：Live Activity 追蹤 8 小時內的事
    static let maxAge: Double = 8 * 3600
    /// compact／minimal 的高（HIG：compact、minimal 同高）
    static let height: CGFloat = 54
    /// 藥丸最窄這麼寬（＝把手的寬；外殼畫面待機時不畫藥丸，2026-11-12）
    static let idleWidth: CGFloat = HomeHandle.width
    static let gap: CGFloat = 14             // 大卡頂列：左右兩半各自離中線
    static let innerGap: CGFloat = 12        // compact：圖示 ↔ 文字
    static let endPad: CGFloat = 18          // 內容 ↔ 膠囊兩端（落在半圓裡）
    static let detachGap: CGFloat = 12
    static let minimalPad: CGFloat = 14      // 分離小藥丸：內容 ↔ 邊
    static let expandedInset: CGFloat = 46   // 大卡左右離螢幕邊＝膠囊上緣離螢幕頂（跟螢幕圓角同心）
    /// compact 膠囊的硬上限（回歸 #18）：再長也要留得下螢幕邊距，且內容槽不得超過它
    static let maxWidth: CGFloat = 900
    /// 單一活動內容的最大文字寬；laWidths 與 laTrailing 共用，避免「量得寬、畫得窄」兩套數字
    static let maxContentWidth: CGFloat = 140

    /// 每個 App 的活動第一次出現的牆上時間（超過 8 小時就收）
    nonisolated(unsafe) static var firstSeen: [String: Double] = [:]

    /// 要顯示哪些：關掉的 App 拿掉、超過 8 小時的拿掉、最多三個（順序照 AppRegistry）
    static func visible(_ acts: [LiveActivity], wall: Double, seen: inout [String: Double], enabled: (String) -> Bool) -> [LiveActivity] {
        let live = Set(acts.map(\.uid))
        for k in Array(seen.keys) where !live.contains(k) { seen[k] = nil }   // 結束了：下次重新算
        var out: [LiveActivity] = []
        for a in acts {
            let t0 = seen[a.uid] ?? wall
            seen[a.uid] = t0
            guard enabled(a.appID), wall - t0 <= maxAge else { continue }
            out.append(a)
        }
        return Array(out.prefix(maxShown))
    }

    // MARK: 設定（設定 › 通用 › 即時動態）

    static func offKey(_ id: String) -> String { "liveActivity.off.\(id)" }
    static let noPreviewKey = "liveActivity.messages.noPreview"
    static let settingApps = ["timers", "alarms", "music", "messages", "facetime", "cliotalk", "weather"]
    static func enabledSetting(_ id: String) -> Bool { !UserDefaults.standard.bool(forKey: offKey(id)) }
    static func setEnabled(_ on: Bool, _ id: String) { UserDefaults.standard.set(!on, forKey: offKey(id)) }
    /// 快照／示範一律全開（不照這台 Mac 的偏好）
    static func enabled(_ id: String) -> Bool { SnapshotPrivacy.active || enabledSetting(id) }
    static var showsMessagePreview: Bool { SnapshotPrivacy.active || !UserDefaults.standard.bool(forKey: noPreviewKey) }

    // MARK: 版面（純函數）

    struct Layout: Equatable {
        var pill: CGRect          // 中間那顆
        var leading: CGRect?      // compact 才有
        var trailing: CGRect      // compact：圖示右邊的值；minimal：中間那顆的內容
        var detached: [CGRect]    // 分離的 minimal（右、左）
    }

    /// 一段字在藥丸裡佔多寬：空字串是 0（不是字型量出來的那一點寬——不然只有圖示的 CarPlay 那顆會變寬、圖示偏左）
    static func textWidth(_ s: String, _ font: NSFont, cap: CGFloat) -> CGFloat { s.isEmpty ? 0 : min(cap, Typo.width(s, font)) }

    /// 藥丸貼合內容（2026-11-13）。single：只有一個活動時 leading／trailing 的內容寬（trail 0＝只有圖示）；minimal：多個活動時各自的內容寬
    static func layout(top: CGFloat, centerX cx: CGFloat = 512, single: (lead: CGFloat, trail: CGFloat)?, minimal: [CGFloat]) -> Layout {
        if let s = single {
            // 回歸 #18：內容槽必須跟膠囊同一個上限。槽比膠囊大就會出現「本體巨大、內容小小」的巨膠囊。
            let trail = min(s.trail, max(0, maxWidth - 2 * endPad - s.lead - innerGap))
            let inner = s.lead + (trail > 0 ? innerGap + trail : 0)
            let w = max(height, inner + 2 * endPad)
            let x0 = cx - inner / 2
            return Layout(pill: CGRect(x: cx - w / 2, y: top, width: w, height: height),
                          leading: CGRect(x: x0, y: top, width: s.lead, height: height),
                          trailing: CGRect(x: x0 + s.lead + (trail > 0 ? innerGap : 0), y: top, width: trail, height: height), detached: [])
        }
        let m0 = minimal.first ?? 0
        let w = max(height, m0 + 2 * minimalPad)   // 圓形；內容寬就變橢圓
        let pill = CGRect(x: cx - w / 2, y: top, width: w, height: height)
        var det: [CGRect] = []
        for (i, mw) in minimal.dropFirst().enumerated() {
            let dw = max(height, mw + 2 * minimalPad)
            det.append(i == 0 ? CGRect(x: pill.maxX + detachGap, y: top, width: dw, height: height)
                              : CGRect(x: pill.minX - detachGap - dw, y: top, width: dw, height: height))
        }
        // 多顆藥丸：主藥丸固定在中間、分離的往右／左長，整組會偏一邊。整組（主＋分離）
        // 以 cx 為中心，間距照 detachGap／minimalPad；上面留白不變（2026-11-17 使用者：均等的間距）。
        let span = det.reduce(pill) { $0.union($1) }
        let dx = cx - span.midX
        if abs(dx) > 0.01 {
            let slot = CGRect(x: cx - m0 / 2, y: top, width: m0, height: height).offsetBy(dx: dx, dy: 0)
            return Layout(pill: pill.offsetBy(dx: dx, dy: 0), leading: nil, trailing: slot,
                          detached: det.map { $0.offsetBy(dx: dx, dy: 0) })
        }
        return Layout(pill: pill, leading: nil, trailing: CGRect(x: cx - m0 / 2, y: top, width: m0, height: height), detached: det)
    }

    /// CarPlay 會話在背景（HomeView 在前面）的那一則：一顆車子圖示，沒有字；點它回 CarPlay，按住不展開。
    /// 用 .message 的呈現（leading 是符號、標題是空的＝沒有 trailing）
    static func carPlayActivity() -> LiveActivity {
        LiveActivity(kind: .message, title: "", detail: "", accent: HPComponents.green, progress: nil, appID: CarPlayApp.id, symbol: "car.fill")
    }
    static func isCarPlay(_ a: LiveActivity) -> Bool { a.appID == CarPlayApp.id }
    /// 藥丸上要顯示的：App 的活動，加上 CarPlay 在背景的那一則（排最後；滿了就擠掉第三個，回 CarPlay 的入口一定在）
    static func pillActivities(_ acts: [LiveActivity], carPlayBehind: Bool) -> [LiveActivity] {
        guard carPlayBehind else { return acts }
        return Array(acts.prefix(maxShown - 1)) + [carPlayActivity()]
    }

    /// 大卡：上緣＝膠囊上緣，左右離螢幕邊也是同一段距離——四邊等距，圓角才真的跟螢幕圓角同心（同一個圓心；2026-11-19
    /// 使用者：注意圓角和同心圓。原本左右貼內容邊線 98.5、上緣卻只離 46，角弧跟螢幕角不同圓心）；高度照內容。
    static func expandedRect(height h: CGFloat, top: CGFloat) -> CGRect {
        CGRect(x: top, y: top, width: Screen.side - 2 * top, height: h)
    }
    static func expandedRadius(_ r: CGRect) -> CGFloat { min(r.height / 2, Screen.concentric(inset: r.minX)) }
    /// 有動作列的 200；音樂照 iOS 音樂的展開版三排（Music.height）；沒有動作的（ClioTalk）矮成膠囊型 150
    static func expandedHeight(_ k: LiveActivity.Kind) -> CGFloat {
        switch k { case .music: return Music.height; case .assistant: return 150; default: return 200 }
    }
    /// 音樂的展開版（照 iOS 音樂的即時動態）：上排封面＋歌名／歌手＋音量條、中排進度與時間、下排三顆不加底的白色控制
    enum Music {
        static let pad: CGFloat = 52          // 四邊內距；封面圓角＝大卡圓角－內距（同心）
        static let art: CGFloat = 116
        static let progressGap: CGFloat = 44  // 封面下緣 → 進度列中線
        static let controlsGap: CGFloat = 84  // 進度列中線 → 控制列中線
        static let controlHalf: CGFloat = 30
        static let controlStep: CGFloat = 176 // 三顆控制的中心距
        static var height: CGFloat { pad + art + progressGap + controlsGap + controlHalf + pad - 8 }
    }

    // MARK: 狀態

    /// 展開的是哪一則活動（LiveActivity.uid）
    nonisolated(unsafe) static var expandedApp: String?
    static let spring = HPMotion.T.liveActivity.spring   // 動效包：點按沒有動量 → 臨界阻尼、不回彈（Design/HPMotionTable.swift）
    nonisolated(unsafe) static var expandAnim = MotionValue("la.expand", spring: spring, from: 0, to: 0, now: 0)
    static func expandT(_ now: Double) -> CGFloat { expandedApp == nil ? 0 : max(0, min(1.06, expandAnim.value(now))) }
    static func expand(_ id: String, now: Double) { expandedApp = id; expandAnim.retarget(1, now: now) }
    /// 收回；本來有展開回 true
    @discardableResult
    static func collapse(_ now: Double) -> Bool {
        guard expandedApp != nil, expandAnim.to != 0 else { return false }
        expandAnim.retarget(0, now: now); return true
    }
    /// 主畫面的問候語：大卡蓋過來時淡出（compact／minimal 只有 62 高，碰不到）
    static func greetingAlpha(_ now: Double) -> CGFloat { 1 - max(0, min(1, expandT(now) * 1.6)) }

    /// 這一幀 compact／minimal 的版面（Shell.pillRect 照它長大）
    nonisolated(unsafe) static var compactPill = Shell.pillSlot
    /// 夜間：只貼回兩隻眼睛（nil＝照原本的作法）；錶面的大膠囊用 faceKeep，主畫面的藥丸沒有眼睛（homeKeep 一直是 nil）
    nonisolated(unsafe) static var faceKeep: CGPath?
    nonisolated(unsafe) static var homeKeep: CGPath?
    /// 兩隻眼睛的外形（略放大一圈蓋住反鋸齒的邊）
    static func eyesPath(cx: CGFloat, cy: CGFloat, sep: CGFloat, rx: CGFloat, ry: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for s: CGFloat in [-1, 1] { p.addEllipse(in: CGRect(x: cx + s * sep - rx - 3, y: cy - ry - 3, width: 2 * rx + 6, height: 2 * ry + 6)) }
        return p
    }

    enum Button: Equatable { case alarmStop, alarmSnooze, timerAdd, timerStop, musicPrev, musicPlay, musicNext, callEnd, messageReply, activityHide, weatherHide }
    enum Hit: Equatable { case pill, minimal(Int), button(Button), card }
    /// 這一幀畫出來的點擊區（index 對 shown）
    nonisolated(unsafe) static var hits: [(Hit, CGRect)] = []
    nonisolated(unsafe) static var shown: [LiveActivity] = []
    nonisolated(unsafe) private static var lastFrameTenth = -1

    /// 每幀（tickShell）：展開的彈簧、音量條在動就要重畫
    static func tick(_ face: Face, _ now: Double) -> Bool {
        var dirty = ActivityBridge.shared.consumeDirty()   // iPhone 那邊的活動有增減
        if expandedApp != nil {
            if !expandAnim.done(now) { dirty = true }
            else if expandAnim.to == 0 { expandedApp = nil; dirty = true }
            if let id = expandedApp, !shown.contains(where: { $0.uid == id }), !shown.isEmpty || Shell.pillT < 0.02 { expandedApp = nil; dirty = true }
        }
        if shown.contains(where: { $0.kind == .music || $0.kind == .assistant }), !HPMotion.reduceMotion {
            let t = Int(now * 12)
            if t != lastFrameTenth { lastFrameTenth = t; dirty = true }
        }
        return dirty
    }

    // MARK: 點

    /// 主畫面／App 上的點按先問這裡；吃掉回 true。open：打開 App（外殼的 shellOpenApp）
    /// home：外殼的藥丸是 Home 鍵（點＝回上一層，2.0 align C）；nil＝錶面上的膠囊（遠端觸控），點照舊打開活動
    static func tap(_ p: CGPoint, long: Bool, now: Double, face: Face, open: (LiveActivity) -> Void, home: (() -> Void)? = nil) -> Bool {
        let hit = hits.last(where: { $0.1.contains(p) })?.0
        if let id = expandedApp, expandAnim.to != 0 {
            guard let a = shown.first(where: { $0.uid == id }) else { collapse(now); return true }
            switch hit {
            case .button(let b)?: perform(b, a, face: face, now: now)
            case .card?, .pill?: collapse(now); open(a)
            default: collapse(now)   // 點大卡外面：收回（這一下不穿過去）
            }
            return true
        }
        switch hit {
        case .pill?:
            if let a = shown.first, isCarPlay(a) { open(a); return true }   // CarPlay 那一顆：點＝回 CarPlay（按住也一樣，沒有大卡）
            if long { if let a = shown.first { expand(a.uid, now: now) }; return true }
            if let home { home(); return true }
            if let a = shown.first { open(a) }
            return true
        case .minimal(let i)?:
            guard i < shown.count else { return true }
            if long, !isCarPlay(shown[i]) { expand(shown[i].uid, now: now) } else { open(shown[i]) }
            return true
        default:
            // 沒有活動時那裡是把手：點按範圍（HomeHandle.tapZone）照舊吃掉點按；外殼上它就是 Home 鍵。
            // 把手隱藏時的那一下在 ShellInput 就擋掉了（只現身），走到這裡的都是看得見的把手、或輔助使用的按下
            guard pillHit.contains(p) else { return false }
            if !long { home?() }
            return true
        }
    }

    /// 點按的命中區：有活動時是整顆藥丸（上下補到 HPTokens.Size.tap 88）；沒有活動時是把手的點按範圍
    static var pillHit: CGRect {
        guard Shell.pillT > 0.02 else { return HomeHandle.tapZone }
        let r = Shell.pillRect(Shell.pillT)
        return r.insetBy(dx: -10, dy: min(0, (r.height - HPTokens.Size.tap) / 2))
    }

    /// 打開 App 之後再帶到那件事（深連結）
    static func follow(_ a: LiveActivity) {
        switch a.kind {
        case .message where a.appID == "messages": MessagesApp.shared.openFromActivity(a.link)   // 2.0 Web App 的通知也是 .message
        case .timer:
            if let s = a.link, let id = Int(s), Shell.timers.timer(id) != nil { TimersApp.shared.selected = id; TimersApp.shared.adding = false }
        default: break   // 鬧鐘：打開 App 就是響鈴畫面（貪睡中是清單，上面有「稍后提醒」）
        }
    }
    /// 外殼開 App＋深連結（selftest 用 navigate 換掉真的開 App）
    static func open(_ a: LiveActivity, navigate: (String) -> Void) {
        if a.appID == ActivityBridge.mirroringAppID { ActivityBridge.openMirroring(); return }   // 不是我們的 App：交給 iPhone Mirroring
        navigate(a.appID)
        follow(a)
    }

    private static func perform(_ b: Button, _ a: LiveActivity, face: Face, now: Double) {
        switch b {
        case .alarmStop: AlarmCenter.shared.stop(face); collapse(now)
        case .alarmSnooze: AlarmCenter.shared.snooze(face); collapse(now)   // 貪睡後 LA 變成倒數版，維持藥丸、收回大卡
        case .timerAdd:
            if let s = a.link, let id = Int(s) { Shell.timers.addTime(id, seconds: 60); Shell.reconcileTimers(face, now: now) }
        case .timerStop:
            if let s = a.link, let id = Int(s) { Shell.removeTimer(id, face: face) }
            collapse(now)
        case .musicPrev, .musicPlay, .musicNext:
            if b == .musicPrev { NowPlayingPoller.shared.control(.previous) }
            if b == .musicPlay { NowPlayingPoller.shared.control(.playPause) }
            if b == .musicNext { NowPlayingPoller.shared.control(.next) }
        case .callEnd: FaceTimeCall.shared.end(); collapse(now)
        case .messageReply: collapse(now); if let v = (NSApp.delegate as? AppDelegate)?.view { v.shellOpenApp(a.appID) }; follow(a); MessagesApp.shared.replyByVoice()   // 2.0 imsg：回覆＝開到對話直接聽
        case .weatherHide:   // 本地收起：這一場降雨不再出現（下一場照常提醒）
            if let s = a.link, let t = Double(s) { WeatherAlert.dismiss(start: Date(timeIntervalSince1970: t)) }
            collapse(now)
        case .activityHide: ActivityBridge.shared.hide(a.link ?? ""); collapse(now)   // iPhone 活動只能在本地收起：結束要 ACActivity 物件，我們只有 descriptor
        }
        face.forceDirty = true
    }

    // MARK: 快照

    static func appID(forDemo k: String) -> String? {
        ["timer": "timers", "alarm": "alarms", "weather": "weather", "music": "music", "call": "facetime", "message": "messages", "cliotalk": "cliotalk",
         "iphone": ActivityBridge.mirroringAppID][k]   // 截圖：--iphone-activity 也餵一則假活動
    }
    /// --live-activity 的音樂、通話（計時器、訊息、ClioTalk 由外殼照舊放）
    static func applyDemo(_ kinds: Set<String>, face: Face) {
        if kinds.contains("music"), let m = AppRegistry.app("music") as? MusicApp { m.applyDemo(page: nil, face: face) }
        if kinds.contains("call") {
            let c = FaceTimeCall.shared
            c.demoElapsed = 42
            c.prepare(FaceTimeApp.demoContacts[0], video: true)
            c.dial(confirmedByUser: true)   // demoElapsed 在：不會真的撥
        }
    }
    /// --live-activity-expanded <kind>：直接停在展開好的大卡
    static func applyExpandedDemo(_ kind: String) {
        guard let id = appID(forDemo: kind) else { return }
        expandedApp = kind == "iphone" ? "\(id)#demo-iphone" : id   // 身分＝LiveActivity.uid
        expandAnim = MotionValue("la.expand", spring: spring, from: HPMotion.frozen("la.expand") == nil ? 1 : 0, to: 1, now: CACurrentMediaTime())
    }
}

// MARK: - 畫

extension Face {
    /// 頂端膠囊要顯示的全部活動（已套用設定、8 小時、最多三個）
    func shellActivities(_ now: Double) -> [LiveActivity] {
        let own = (AppRegistry.all + AppProviders.activityApps).compactMap { $0.liveActivity(face: self, now: now) }   // 2.0 Web App：開著的、背景在播的也問
        let remote = ActivityBridge.shared.liveActivities(now: now)   // iPhone 轉來的排前面：像系統的一部分
        return LiveActivityStack.visible(remote + own, wall: Date().timeIntervalSince1970, seen: &LiveActivityStack.firstSeen,
                                         enabled: LiveActivityStack.enabled)
    }

    /// 頂端藥丸上的全部（App 的活動＋CarPlay 在背景的那一則）；錶面的大膠囊、海報、VoiceOver 的說明仍用 shellActivities
    func pillActivities(_ now: Double) -> [LiveActivity] {
        LiveActivityStack.pillActivities(shellActivities(now), carPlayBehind: !HeroPull.on && SourceSwitcher.carPlayBehind(self))   // 片頭不跟這台 Mac 有沒有接上手機
    }

    private static let laValueFont = Face.rounded(32, weight: .bold)
    private static let laNameFont = Face.rounded(28, weight: .semibold)
    private static let laMiniFont = Face.rounded(26, weight: .bold)

    /// compact 的內容寬
    private func laWidths(_ a: LiveActivity) -> (lead: CGFloat, trail: CGFloat, mini: CGFloat) {
        typealias S = LiveActivityStack
        switch a.kind {
        case .timer, .alarm, .weather:
            // 與 laTrailing 的 Face.clipped(..., 140) 對齊：量測用同一段被截斷的字，否則槽會比內容寬出好幾倍
            let s = Face.clipped(a.detail, Self.laValueFont, LiveActivityStack.maxContentWidth)
            return (40, min(LiveActivityStack.maxContentWidth, Typo.width(s, Self.laValueFont)), 38)
        case .music, .assistant: return (40, 40, 34)
        case .call: return (40, S.textWidth(a.detail, Self.laValueFont, cap: 140), S.textWidth(a.detail, Self.laMiniFont, cap: 110))
        case .message: return (40, S.textWidth(a.title, Self.laNameFont, cap: 150), 34)   // CarPlay 在背景那一則沒有字：0，整顆是一顆圓
        case .iphone: return (40, S.textWidth(a.detail, Self.laValueFont, cap: 150), 34)
        }
    }

    /// 算好這一幀的 compact／minimal 版面（Shell.pillRect 照它長大）
    func laLayout(_ acts: [LiveActivity]) -> LiveActivityStack.Layout {
        if acts.count == 1 {
            let w = laWidths(acts[0])
            return LiveActivityStack.layout(top: Shell.pillTop, single: (w.lead, w.trail), minimal: [])
        }
        return LiveActivityStack.layout(top: Shell.pillTop, single: nil, minimal: acts.map { laWidths($0).mini })
    }

    /// 頂端藥丸的活動層：r＝這一幀的藥丸（把手 → compact 的插值），t＝長大進度。畫本體與內容（沒有眼睛）
    func drawActivityStack(_ g: CGContext, _ r: CGRect, t: CGFloat, acts: [LiveActivity], now: Double) {
        typealias S = LiveActivityStack
        S.hits = []; S.shown = acts
        guard !acts.isEmpty else {   // 活動剛結束、膠囊還在縮回去
            laBody(g, r, radius: r.height / 2, key: .white, backdrop: g.makeImage()); return
        }
        let lay = laLayout(acts)
        let expandedAct = S.expandedApp.flatMap { id in acts.first { $0.uid == id } }
        let e = expandedAct == nil ? 0 : S.expandT(now)
        let main = expandedAct ?? acts[0]
        let backdrop = g.makeImage()
        // 本體：膠囊 → 大卡（同一個形狀變形，不是換圖）
        let big = S.expandedRect(height: S.expandedHeight(main.kind), top: r.minY)
        let body = Shell.lerp(r, big, min(1, e))
        let rad = r.height / 2 + (S.expandedRadius(big) - r.height / 2) * min(1, e)
        laBody(g, body, radius: rad, key: main.accent, backdrop: backdrop, dim: 0.66 + 0.24 * min(1, e))   // 展開成大卡時壓暗到接近不透明（像 iOS 的島），背後的圖示不透上來搶眼
        // 分離的小藥丸：從膠囊右緣分出去；展開時收起
        let dAlpha = max(0, min(1, (t - 0.3) / 0.7)) * (1 - min(1, e * 2))
        for (i, d) in lay.detached.enumerated() where i + 1 < acts.count && dAlpha > 0.01 {
            let from = CGRect(x: r.maxX - d.width, y: d.minY, width: d.width, height: d.height)
            let dr = Shell.lerp(from, d, t)
            g.saveGState(); g.setAlpha(dAlpha)
            laBody(g, dr, radius: dr.height / 2, key: acts[i + 1].accent, backdrop: backdrop)
            laMinimal(g, acts[i + 1], in: dr.insetBy(dx: S.minimalPad, dy: 0), now: now)
            g.restoreGState()
            S.hits.append((.minimal(i + 1), dr.insetBy(dx: -4, dy: min(0, (dr.height - 88) / 2))))
        }
        // compact／minimal 內容：展開時先淡出
        let ca = max(0, min(1, (t - 0.3) / 0.7)) * max(0, 1 - e / 0.3)
        if ca > 0.01 {
            g.saveGState(); g.setAlpha(ca)
            if acts.count == 1, let lead = lay.leading {
                laLeading(g, acts[0], center: CGPoint(x: lead.midX, y: lead.midY), size: 40, now: now)
                laTrailing(g, acts[0], in: lay.trailing, now: now)
            } else {
                laMinimal(g, acts[0], in: lay.trailing, now: now)
            }
            g.restoreGState()
        }
        S.hits.insert((.pill, r.insetBy(dx: -10, dy: min(0, (r.height - 88) / 2))), at: 0)
        // 大卡內容：照最後的大卡排版，整塊跟著外框一起長（等比縮放到這一刻的外框、錨在上緣中點），不會只露出半個字；
        // 跟 compact 內容交疊淡入（0.15 起，compact 0.3 才淡完，中間沒有空白的黑卡），裁在外框裡
        if let a = expandedAct {
            let ea = max(0, min(1, (e - 0.15) / 0.45))
            S.hits.append((.card, body))
            if ea > 0.01 {
                g.saveGState()
                g.addPath(laPath(body, radius: rad)); g.clip()
                g.setAlpha(ea)
                let k = min(1, min(body.width / big.width, body.height / big.height))
                g.translateBy(x: body.midX, y: body.minY); g.scaleBy(x: k, y: k); g.translateBy(x: -big.midX, y: -big.minY)
                laExpanded(g, a, in: big, now: now)
                g.restoreGState()
            }
        }
    }

    /// 膠囊／大卡本體：材質跟著年代；外圈 key line 用活動主色
    private func laPath(_ rect: CGRect, radius: CGFloat) -> CGPath {
        radius >= rect.height / 2 - 0.5
            ? CGPath(roundedRect: rect, cornerWidth: rect.height / 2, cornerHeight: rect.height / 2, transform: nil)
            : continuousRoundedRect(rect, radius: radius)
    }
    private func laBody(_ g: CGContext, _ rect: CGRect, radius: CGFloat, key: NSColor, backdrop: CGImage?, dim: CGFloat = 0.66) {
        let path = laPath(rect, radius: radius)
        g.saveGState()
        g.setShadow(offset: CGSize(width: 0, height: 6), blur: 22, color: NSColor(white: 0, alpha: 0.28).cgColor)
        g.addPath(path); g.setFillColor(NSColor.black.cgColor); g.fillPath()
        g.restoreGState()
        let look = capsuleLook()
        if look == .glass || look == .smoke, let bd = backdrop, let blur = laBlur(bd, rect) {
            // 深色玻璃：底下模糊透上來、壓暗到字看得清；頂部一道內光
            g.saveGState(); g.addPath(path); g.clip()
            drawUpright(g, blur.image, in: blur.rect)
            g.setFillColor(NSColor(white: 0.02, alpha: dim).cgColor); g.fill(rect)
            let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [NSColor(white: 1, alpha: 0.10).cgColor, NSColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 1])!
            g.drawLinearGradient(glow, start: CGPoint(x: 0, y: rect.minY), end: CGPoint(x: 0, y: rect.minY + min(40, rect.height * 0.4)), options: [])
            g.restoreGState()
        }
        g.saveGState()
        g.addPath(path); g.setStrokeColor(key.withAlphaComponent(0.3).cgColor); g.setLineWidth(2); g.strokePath()
        g.restoreGState()
    }

    /// 底下那一塊模糊（像素座標裁一塊、高斯模糊；同一塊、同一秒用快取）
    private func laBlur(_ shot: CGImage, _ rect: CGRect) -> (image: CGImage, rect: CGRect)? {
        let sc = CGFloat(shot.width) / 1024
        let r = rect.insetBy(dx: -24, dy: -24).intersection(CGRect(x: 0, y: 0, width: 1024, height: 1024)).integral
        guard r.width > 1, r.height > 1 else { return nil }
        let key = "\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height))|\(shot.width)|\(Int(Date().timeIntervalSince1970))"
        if let c = Self.laBlurCache, c.key == key { return (c.image, c.rect) }
        guard let crop = shot.cropping(to: CGRect(x: r.minX * sc, y: r.minY * sc, width: r.width * sc, height: r.height * sc)) else { return nil }
        let ci = CIImage(cgImage: crop)
        let out = ci.clampedToExtent().applyingFilter("CIGaussianBlur", parameters: ["inputRadius": 16 * sc]).cropped(to: ci.extent)
        guard let img = Face.ciContext.createCGImage(out, from: ci.extent) else { return nil }
        Self.laBlurCache = (key, img, r)
        return (img, r)
    }
    nonisolated(unsafe) private static var laBlurCache: (key: String, image: CGImage, rect: CGRect)?

    // MARK: 內容

    /// leading：環、封面、符號、ClioTalk 的珠
    private func laLeading(_ g: CGContext, _ a: LiveActivity, center c: CGPoint, size s: CGFloat, now: Double) {
        let box = CGRect(x: c.x - s / 2, y: c.y - s / 2, width: s, height: s)
        switch a.kind {
        case .timer: laRing(g, a, center: c, radius: s / 2 - 4, width: s * 0.15)
        case .music:
            g.saveGState(); g.addPath(continuousRoundedRect(box, radius: s * 0.22)); g.clip()
            if let art = NowPlayingPage.shared.artwork(face: self) { drawUpright(g, art, in: box) }   // 2.0 v2-music：跟正在播放同一張封面
            else { g.setFillColor(a.accent.cgColor); g.fill(box); drawSymbol(g, "music.note", in: box.insetBy(dx: s * 0.24, dy: s * 0.22), color: .white) }
            g.restoreGState()
        case .call: drawSymbol(g, a.symbol ?? "phone.fill", in: box.insetBy(dx: 0, dy: s * 0.14), color: a.accent)
        case .alarm: drawSymbol(g, a.symbol ?? "alarm.fill", in: box.insetBy(dx: s * 0.04, dy: s * 0.04), color: a.accent)
        case .weather: drawSymbol(g, a.symbol ?? "umbrella.fill", in: box.insetBy(dx: s * 0.04, dy: s * 0.06), color: a.accent)
        case .message: drawSymbol(g, a.symbol ?? "message.fill", in: box.insetBy(dx: s * 0.04, dy: s * 0.08), color: a.accent)
        case .iphone: laPhone(g, in: box.insetBy(dx: s * 0.12, dy: s * 0.04), color: a.accent)
        case .assistant:
            let grad = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [NSColor.white.cgColor, a.accent.cgColor, a.accent.withAlphaComponent(0.6).cgColor] as CFArray,
                                  locations: [0, 0.55, 1])!
            g.saveGState(); g.addEllipse(in: box.insetBy(dx: 3, dy: 3)); g.clip()
            g.drawRadialGradient(grad, startCenter: CGPoint(x: c.x - s * 0.15, y: c.y - s * 0.15), startRadius: 0, endCenter: c, endRadius: s / 2, options: [.drawsAfterEndLocation])
            g.restoreGState()
        }
    }

    /// iPhone 的小圖示：描邊手機（實心的 SF Symbol 在這個尺寸會變成一塊色塊）
    private func laPhone(_ g: CGContext, in r: CGRect, color: NSColor) {
        let w = r.width, h = r.height
        let body = CGRect(x: r.midX - w * 0.34, y: r.minY, width: w * 0.68, height: h)
        let lw = max(2.5, w * 0.09)
        g.saveGState()
        g.setStrokeColor(color.cgColor); g.setLineWidth(lw); g.setLineJoin(.round)
        g.addPath(CGPath(roundedRect: body.insetBy(dx: lw / 2, dy: lw / 2), cornerWidth: w * 0.16, cornerHeight: w * 0.16, transform: nil))
        g.strokePath()
        let sp = CGRect(x: body.midX - w * 0.07, y: body.minY + h * 0.12, width: w * 0.14, height: max(2, h * 0.035))
        g.setFillColor(color.cgColor)
        g.addPath(CGPath(roundedRect: sp, cornerWidth: sp.height / 2, cornerHeight: sp.height / 2, transform: nil))
        g.fillPath()
        g.restoreGState()
    }

    private func laRing(_ g: CGContext, _ a: LiveActivity, center c: CGPoint, radius rr: CGFloat, width w: CGFloat) {
        g.saveGState()
        g.setLineWidth(w); g.setLineCap(.round)
        g.setStrokeColor(a.accent.withAlphaComponent(0.28).cgColor)
        g.addArc(center: c, radius: rr, startAngle: 0, endAngle: .pi * 2, clockwise: false); g.strokePath()
        g.setStrokeColor(a.accent.cgColor)
        g.addArc(center: c, radius: rr, startAngle: -.pi / 2, endAngle: -.pi / 2 + .pi * 2 * CGFloat(a.progress ?? 1), clockwise: false); g.strokePath()
        g.restoreGState()
    }

    /// 跳動的音量條（音樂、ClioTalk 回答中）；減少動態效果時靜止
    private func laBars(_ g: CGContext, in r: CGRect, color: NSColor, now: Double) {
        let n = 4, bw = r.width / CGFloat(n * 2 - 1)
        let still: [CGFloat] = [0.45, 0.85, 0.6, 0.35]
        for i in 0..<n {
            let k = HPMotion.reduceMotion || HPMotion.frozen("la.expand") != nil ? still[i]
                : 0.3 + 0.7 * CGFloat(abs(sin(now * (2.4 + Double(i) * 0.7) + Double(i) * 1.3)))
            let h = max(bw, r.height * k)
            let bar = CGRect(x: r.minX + CGFloat(i) * bw * 2, y: r.midY - h / 2, width: bw, height: h)
            g.addPath(CGPath(roundedRect: bar, cornerWidth: bw / 2, cornerHeight: bw / 2, transform: nil))
        }
        g.setFillColor(color.cgColor); g.fillPath()
    }

    /// trailing：要看的那個值（倒數、通話秒數、寄件人）或音量條
    private func laTrailing(_ g: CGContext, _ a: LiveActivity, in slot: CGRect, now: Double) {
        switch a.kind {
        case .timer, .call, .iphone, .alarm, .weather:
            let s = Face.clipped(a.detail, Self.laValueFont, 140), w = Typo.width(s, Self.laValueFont)
            HPNumeric.draw(g, self, key: "la.\(a.uid)", s, font: Self.laValueFont, x: slot.midX - w / 2, y: slot.midY + 11.5, color: a.accent, now: now)   // 動效包：數字轉場（HIG-LA-105）
        case .message:
            let s = Face.clipped(a.title, Self.laNameFont, 150), w = Typo.width(s, Self.laNameFont)
            drawLeft(g, s, font: Self.laNameFont, x: slot.midX - w / 2, y: slot.midY + 10, color: .white)
        case .music, .assistant:
            laBars(g, in: CGRect(x: slot.midX - 20, y: slot.midY - 16, width: 40, height: 32), color: a.accent, now: now)
        }
    }

    /// minimal：小到只剩一格也要有資訊（環、音量條、秒數）
    private func laMinimal(_ g: CGContext, _ a: LiveActivity, in slot: CGRect, now: Double) {
        let c = CGPoint(x: slot.midX, y: slot.midY)
        switch a.kind {
        case .timer: laRing(g, a, center: c, radius: 15, width: 6)
        case .music, .assistant: laBars(g, in: CGRect(x: c.x - 17, y: c.y - 14, width: 34, height: 28), color: a.accent, now: now)
        case .message: drawSymbol(g, a.symbol ?? "message.fill", in: CGRect(x: c.x - 17, y: c.y - 15, width: 34, height: 30), color: a.accent)
        case .iphone: laPhone(g, in: CGRect(x: c.x - 11, y: c.y - 17, width: 22, height: 34), color: a.accent)
        case .alarm: drawSymbol(g, a.symbol ?? "alarm.fill", in: CGRect(x: c.x - 17, y: c.y - 16, width: 34, height: 32), color: a.accent)
        case .weather: drawSymbol(g, a.symbol ?? "umbrella.fill", in: CGRect(x: c.x - 17, y: c.y - 16, width: 34, height: 32), color: a.accent)
        case .call:
            let s = Face.clipped(a.detail, Self.laMiniFont, 110), w = Typo.width(s, Self.laMiniFont)
            drawLeft(g, s, font: Self.laMiniFont, x: c.x - w / 2, y: c.y + 9.5, color: a.accent)
        }
    }

    /// 大卡：頂列＝compact 的放大版（左 leading＋App 名、右 trailing），下面標題與動作
    private func laExpanded(_ g: CGContext, _ a: LiveActivity, in R: CGRect, now: Double) {
        typealias S = LiveActivityStack
        if a.kind == .music { laExpandedMusic(g, a, in: R, now: now); return }
        let cy = R.minY + S.height / 2, side: CGFloat = 36
        let eyesL = 512 - S.gap
        // 左上：leading＋App 名（到中線前留 gap）
        let lead = CGPoint(x: R.minX + side + 26, y: cy)
        laLeading(g, a, center: lead, size: 52, now: now)
        let small = Face.rounded(28, weight: .semibold)
        if let name = AppRegistry.app(a.appID)?.title ?? (a.kind == .iphone ? a.title : nil) {
            let x = lead.x + 26 + 16
            drawLeft(g, Face.clipped(name, small, eyesL - x), font: small, x: x, y: cy + 10, color: NSColor.white.withAlphaComponent(0.6))
        }
        // 右上：trailing 放大
        let right = R.maxX - side
        switch a.kind {
        case .timer, .call, .alarm, .weather:
            let f = Face.rounded(a.kind == .call ? 44 : 52, weight: .bold)
            let s = Face.clipped(a.detail, f, 300), w = Typo.width(s, f)
            HPNumeric.draw(g, self, key: "la.big.\(a.uid)", s, font: f, x: right - w, y: cy + (a.kind == .call ? 16 : 19), color: a.accent, now: now)   // 動效包
        case .message:
            let f = Face.rounded(30, weight: .semibold), s = Face.clipped(a.title, f, right - 512 - S.gap), w = Typo.width(s, f)
            drawLeft(g, s, font: f, x: right - w, y: cy + 11, color: .white)
        case .iphone:
            let f = Face.rounded(44, weight: .bold)
            let s = Face.clipped(a.detail, f, 300), w = Typo.width(s, f)
            HPNumeric.draw(g, self, key: "la.big.\(a.uid)", s, font: f, x: right - w, y: cy + 16, color: a.accent, now: now)
        case .music, .assistant:
            laBars(g, in: CGRect(x: right - 52, y: cy - 20, width: 52, height: 40), color: a.accent, now: now)
        }
        // 下面：標題（左）＋動作（右，88 高、填色，不疊玻璃）
        let rowTop = R.minY + S.height + 6, rowBottom = R.maxY - (a.kind == .music ? 48 : 24)
        let rowMid = (rowTop + rowBottom) / 2
        var buttons: [(S.Button, String?, String?, NSColor, NSColor)] = []   // (動作, 符號, 字, 底色, 前景)
        let fill = NSColor(white: 1, alpha: 0.16)
        switch a.kind {
        case .timer:
            if a.link != nil {
                buttons = [(.timerAdd, nil, "+1:00", fill, .white),   // l10n-ignore：時間
                           (.timerStop, "xmark", nil, a.accent.withAlphaComponent(0.3), a.accent)]
            }
        case .music:
            let playing = NowPlayingPage.shared.demo?.info.playing ?? nowPlaying.info?.playing ?? true
            buttons = [(.musicPrev, "backward.fill", nil, fill, .white), (.musicPlay, playing ? "pause.fill" : "play.fill", nil, fill, .white),
                       (.musicNext, "forward.fill", nil, fill, .white)]
        case .call: buttons = [(.callEnd, "phone.down.fill", nil, srgb(0xff3b30), .white)]
        case .alarm:   // 響鈴：稍后＋停止；貪睡中：只有停止（取消貪睡）
            let stop = (S.Button.alarmStop, String?.none, Optional(L("la.alarm.stop", "停止")), a.accent.withAlphaComponent(0.3), a.accent)
            buttons = a.link == "snooze" ? [stop] : [(.alarmSnooze, nil, L("la.alarm.snooze", "稍后"), fill, .white), stop]
        case .message: buttons = [(.messageReply, nil, L("la.message.reply", "回复"), fill, .white)]
        case .iphone: buttons = [(.activityHide, nil, L("la.iphone.hide", "收起"), fill, .white)]
        case .weather: buttons = [(.weatherHide, nil, L("la.iphone.hide", "收起"), fill, .white)]   // 同一個「收起」，本地收起這一場雨
        case .assistant: break
        }
        var x = right
        let bf = Face.rounded(32, weight: .semibold)
        for (b, sym, text, bg, fg) in buttons.reversed() {
            let w = text.map { max(88, Typo.width($0, bf) + 64) } ?? 88
            let br = CGRect(x: x - w, y: rowMid - 44, width: w, height: 88)
            g.addPath(CGPath(roundedRect: br, cornerWidth: 44, cornerHeight: 44, transform: nil)); g.setFillColor(bg.cgColor); g.fillPath()
            if let sym { drawSymbol(g, sym, in: br.insetBy(dx: (w - 36) / 2, dy: 26), color: fg) }
            if let text { drawLeft(g, text, font: bf, x: br.midX - Typo.width(text, bf) / 2, y: br.midY + 11.5, color: fg) }
            LiveActivityStack.hits.append((.button(b), br.insetBy(dx: -4, dy: -4)))
            x = br.minX - 16
        }
        let textW = x - (R.minX + side) - 8
        let tf = Face.rounded(34, weight: .semibold), sf = Face.rounded(30, weight: .medium)
        let (title, sub): (String, String?) = {
            switch a.kind {
            case .timer, .alarm, .weather: return (a.title, nil)
            case .music: return (a.title, a.detail)
            case .call: return (a.title, nil)
            case .message: return (a.detail, nil)
            case .assistant: return (a.detail, nil)
            case .iphone: return (a.title, L("la.iphone.from", "来自 iPhone"))
            }
        }()
        let tx = R.minX + side
        if let sub {
            drawLeft(g, Face.clipped(title, tf, textW), font: tf, x: tx, y: rowMid - 4, color: .white)
            drawLeft(g, Face.clipped(sub, sf, textW), font: sf, x: tx, y: rowMid + 34, color: NSColor.white.withAlphaComponent(0.6))
        } else {
            drawLeft(g, Face.clipped(title, tf, textW), font: tf, x: tx, y: rowMid + 12, color: .white)
        }
        if a.kind == .music {   // 進度
            let bar = CGRect(x: tx, y: R.maxY - 36, width: R.width - 2 * side, height: 8)
            g.addPath(CGPath(roundedRect: bar, cornerWidth: 4, cornerHeight: 4, transform: nil)); g.setFillColor(NSColor(white: 1, alpha: 0.2).cgColor); g.fillPath()
            let done = CGRect(x: bar.minX, y: bar.minY, width: bar.width * CGFloat(max(0, min(1, a.progress ?? 0))), height: bar.height)
            g.addPath(CGPath(roundedRect: done, cornerWidth: 4, cornerHeight: 4, transform: nil)); g.setFillColor(NSColor.white.cgColor); g.fillPath()
        }
    }

    /// 音樂的大卡（照 iOS 音樂的即時動態展開版）：
    /// 上排＝封面（左上，圓角跟大卡同心）＋歌名／歌手＋音量條（右，跟 compact 的左右位置一致）；
    /// 中排＝已播放 · 進度條 · −剩餘；下排＝上一首／播放暫停／下一首，置中、白色、不加底（官方正在播放同一套）
    private func laExpandedMusic(_ g: CGContext, _ a: LiveActivity, in R: CGRect, now: Double) {
        typealias M = LiveActivityStack.Music
        let p = M.pad
        let art = CGRect(x: R.minX + p, y: R.minY + p, width: M.art, height: M.art)
        let artRadius = HPTokens.Radius.concentric(parent: LiveActivityStack.expandedRadius(R), padding: p)
        g.saveGState(); g.addPath(continuousRoundedRect(art, radius: artRadius)); g.clip()
        if let img = NowPlayingPage.shared.artwork(face: self) { drawUpright(g, img, in: art) }
        else { g.setFillColor(a.accent.cgColor); g.fill(art); drawSymbol(g, "music.note", in: art.insetBy(dx: M.art * 0.28, dy: M.art * 0.26), color: .white) }
        g.restoreGState()
        let barsW: CGFloat = 52, barsH: CGFloat = 40
        laBars(g, in: CGRect(x: R.maxX - p - barsW, y: art.midY - barsH / 2, width: barsW, height: barsH), color: a.accent, now: now)
        let tx = art.maxX + 28, tw = R.maxX - p - barsW - 24 - tx
        let tf = HPType.sf(38, .semibold), af = HPType.sf(34, .regular)
        drawLeft(g, Face.clipped(a.title, tf, tw), font: tf, x: tx, y: art.midY - 6, color: .white)
        drawLeft(g, Face.clipped(a.detail, af, tw), font: af, x: tx, y: art.midY + 38, color: NSColor.white.withAlphaComponent(0.6))

        // 進度：有時長才寫時間；時間欄寬固定（照「00:00」），數字跳動時進度條不晃
        let state = NowPlayingPage.shared.state(face: self)?.info
        let py = art.maxY + M.progressGap
        let lf = FaceType.sf(26, .semibold), gray = NSColor.white.withAlphaComponent(0.6)
        var barL = R.minX + p, barR = R.maxX - p
        if let i = state, i.duration > 0 {
            let pos = min(i.duration, i.fixed || !i.playing ? i.position : i.position + max(0, now - i.stamp) * max(0.25, i.rate))
            let col = Typo.width(i.duration >= 3600 ? "00:00:00" : "00:00", lf) + 8
            let l = NowPlayingPage.clock(pos), r = "\u{2212}" + NowPlayingPage.clock(i.duration - pos)
            drawLeft(g, l, font: lf, x: barL, y: py + lf.capHeight / 2, color: gray)
            drawLeft(g, r, font: lf, x: barR - Typo.width(r, lf), y: py + lf.capHeight / 2, color: gray)
            barL += col + 16; barR -= col + 16
        }
        let bar = CGRect(x: barL, y: py - 5, width: max(0, barR - barL), height: 10)
        g.addPath(CGPath(roundedRect: bar, cornerWidth: 5, cornerHeight: 5, transform: nil)); g.setFillColor(NSColor(white: 1, alpha: 0.22).cgColor); g.fillPath()
        let done = CGRect(x: bar.minX, y: bar.minY, width: max(bar.height, bar.width * CGFloat(max(0, min(1, a.progress ?? 0)))), height: bar.height)
        g.addPath(CGPath(roundedRect: done, cornerWidth: 5, cornerHeight: 5, transform: nil)); g.setFillColor(NSColor.white.cgColor); g.fillPath()

        // 控制：置中三顆，白色、不加底；播放／暫停比兩側大一號
        let cy = py + M.controlsGap
        let playing = NowPlayingPage.shared.demo?.info.playing ?? nowPlaying.info?.playing ?? true
        let items: [(LiveActivityStack.Button, String, CGFloat, CGFloat)] = [   // (動作, 符號, 中心 x 位移, 符號寬)
            (.musicPrev, "backward.fill", -M.controlStep, 64), (.musicPlay, playing ? "pause.fill" : "play.fill", 0, 52),
            (.musicNext, "forward.fill", M.controlStep, 64)]
        for (b, sym, dx, w) in items {
            let c = CGPoint(x: R.midX + dx, y: cy)
            let h: CGFloat = b == .musicPlay ? M.controlHalf * 2 : 40
            drawSymbol(g, sym, in: CGRect(x: c.x - w / 2, y: c.y - h / 2, width: w, height: h), color: .white)
            LiveActivityStack.hits.append((.button(b), CGRect(x: c.x - 60, y: c.y - 50, width: 120, height: 100)))
        }
    }

    // MARK: 錶面上的大膠囊（main.swift drawIsland 叫）

    /// 錶面大膠囊除了計時器與音樂，還有沒有別的活動要它長大
    func faceHasOtherActivity(_ now: Double) -> Bool {
        Face.growsCapsule(shellActivities(now), musicActive: musicActive(now))
    }

    /// 哪些活動值得把錶面膠囊長成 880×230（回歸 #17b，2026-11-08 錄影）：
    /// 1. 沒有可讀文字（標題與細節都空）的活動不長大——長大後就是一顆空的深色藥丸；
    /// 2. `.iphone`（iPhone 鏡像）只有 App 名＋經過時間，一律不長大，只走分離小藥丸；
    /// 3. `.music` 由錶面自己畫「正在播放」，只有在沒有 musicActive 時才算別的活動。
    static func growsCapsule(_ acts: [LiveActivity], musicActive: Bool) -> Bool {
        acts.contains { a in
            let hasText = !a.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !a.detail.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            guard hasText else { return false }
            switch a.kind {
            case .iphone: return false
            case .music: return !musicActive
            case .call, .message, .assistant, .alarm, .weather, .timer: return true
            }
        }
    }

    /// 錶面的大膠囊（rect，眼睛在 ex、大小 ke）長開時：主活動不是計時器／正在播放就由這裡畫；其他活動畫成膠囊下方的 minimal；
    /// 夜間記下眼睛那一段。回 true＝主活動已經畫了（不用再畫音樂）
    @discardableResult
    func drawFaceActivities(_ g: CGContext, rect: CGRect, eyesX ex: CGFloat, eyesK ke: CGFloat, lt: CGFloat, now: Double, red: Bool) -> Bool {
        LiveActivityStack.faceKeep = lt > 0.02 ? LiveActivityStack.eyesPath(cx: ex, cy: rect.midY, sep: cur.sep * ke, rx: cur.rx * ke, ry: cur.ry * ke) : nil
        guard lt > 0.02 else { return false }
        var acts = shellActivities(now).map { a -> LiveActivity in
            var a = a   // 2.0 P07：床頭夜灯照舊暗红；自畫夜間紅的 Modular 用夜間紅；其他夜間錶面畫白（映射後＝亮紅）
            a.accent = red ? srgb(0xb3261e) : nightOwnPalette ? HPTokens.Night.primary : Shell.nightTint(a.accent, self)
            return a
        }
        // 錶面的計時器、正在播放照舊由錶面自己畫（timerEnd、nowPlaying）
        let mainIsFace: Bool
        if timerEnd != nil { acts.removeAll { $0.kind == .timer }; mainIsFace = true }
        else if musicActive(now), let i = acts.firstIndex(where: { $0.kind == .music }), i == 0 || !acts.contains(where: { $0.kind != .music }) {
            acts.remove(at: i); mainIsFace = true
        } else { mainIsFace = false }
        var drew = false
        if !mainIsFace, let a = acts.first {
            g.saveGState(); g.setAlpha(min(1, (lt - 0.3) / 0.7))
            let c = CGPoint(x: rect.midX, y: rect.midY)
            drawLeft(g, Face.clipped(a.title, Self.rounded(34, weight: .bold), rect.maxX - 260 - (rect.minX + 300)), font: Self.rounded(34, weight: .bold),
                     x: rect.minX + 300, y: c.y - 14, color: a.accent)
            drawLeft(g, Face.clipped(a.kind == .message ? a.detail : (AppRegistry.app(a.appID)?.title ?? ""), Self.rounded(30, weight: .semibold), rect.maxX - 260 - (rect.minX + 300)),
                     font: Self.rounded(30, weight: .semibold), x: rect.minX + 300, y: c.y + 36,
                     color: nightOwnPalette && !red ? HPTokens.Night.secondary : NSColor.white.withAlphaComponent(red ? 0.35 : 0.6))
            let rc = CGPoint(x: rect.maxX - 104, y: c.y)
            switch a.kind {
            case .call:
                let f = Self.rounded(64, weight: .semibold), s = a.detail, w = Typo.width(s, f)
                drawLeft(g, s, font: f, x: rc.x - 64 - 24 - w, y: c.y + 23, color: a.accent)
                drawSymbol(g, a.symbol ?? "phone.fill", in: CGRect(x: rc.x - 52, y: rc.y - 40, width: 104, height: 80), color: a.accent)
            case .music, .assistant: laBars(g, in: CGRect(x: rc.x - 52, y: rc.y - 40, width: 104, height: 80), color: a.accent, now: now)
            case .message: drawSymbol(g, a.symbol ?? "message.fill", in: CGRect(x: rc.x - 52, y: rc.y - 46, width: 104, height: 92), color: a.accent)
            case .timer: laRing(g, a, center: rc, radius: 52, width: 15)
            case .alarm, .weather:
                let f = Self.rounded(64, weight: .semibold), w = Typo.width(a.detail, f)
                drawLeft(g, a.detail, font: f, x: rc.x - 52 - 24 - w, y: c.y + 23, color: a.accent)
                drawSymbol(g, a.symbol ?? (a.kind == .weather ? "umbrella.fill" : "alarm.fill"), in: CGRect(x: rc.x - 46, y: rc.y - 42, width: 92, height: 84), color: a.accent)
            case .iphone:
                let f = Self.rounded(56, weight: .bold), w = Typo.width(a.detail, f)
                drawLeft(g, a.detail, font: f, x: rc.x - 52 - 24 - w, y: c.y + 20, color: a.accent)
                laPhone(g, in: CGRect(x: rc.x - 32, y: rc.y - 40, width: 64, height: 80), color: a.accent)
            }
            g.restoreGState()
            acts.removeFirst(); drew = true
        }
        // 其他活動：膠囊正下方一排分離的 minimal（錶面的大膠囊幾乎滿寬，旁邊放不下）
        let d: CGFloat = 104
        let ws = acts.map { a -> CGFloat in a.kind == .call ? max(d, Typo.width(a.detail, Self.rounded(40, weight: .bold)) + 56) : d }
        var x = rect.midX - (ws.reduce(0, +) + CGFloat(max(0, ws.count - 1)) * 18) / 2
        for (a, w) in zip(acts, ws) {
            let r = CGRect(x: x, y: rect.maxY + 20, width: w, height: d)
            g.saveGState(); g.setAlpha(min(1, (lt - 0.3) / 0.7))
            g.addPath(CGPath(roundedRect: r, cornerWidth: d / 2, cornerHeight: d / 2, transform: nil))
            g.setFillColor((red ? srgb(0x140403) : nightOwnPalette ? HPTokens.Night.fill : NSColor(white: 0, alpha: 0.82)).cgColor); g.fillPath()
            g.addPath(CGPath(roundedRect: r, cornerWidth: d / 2, cornerHeight: d / 2, transform: nil))
            g.setStrokeColor(a.accent.withAlphaComponent(0.3).cgColor); g.setLineWidth(2); g.strokePath()
            let c = CGPoint(x: r.midX, y: r.midY)
            switch a.kind {
            case .timer: laRing(g, a, center: c, radius: 26, width: 9)
            case .music, .assistant: laBars(g, in: CGRect(x: c.x - 28, y: c.y - 24, width: 56, height: 48), color: a.accent, now: now)
            case .message: drawSymbol(g, a.symbol ?? "message.fill", in: CGRect(x: c.x - 28, y: c.y - 25, width: 56, height: 50), color: a.accent)
            case .call:
                let f = Self.rounded(40, weight: .bold), w2 = Typo.width(a.detail, f)
                drawLeft(g, a.detail, font: f, x: c.x - w2 / 2, y: c.y + 14, color: a.accent)
            case .iphone: laPhone(g, in: CGRect(x: c.x - 18, y: c.y - 26, width: 36, height: 52), color: a.accent)
            case .alarm, .weather: drawSymbol(g, a.symbol ?? (a.kind == .weather ? "umbrella.fill" : "alarm.fill"), in: CGRect(x: c.x - 26, y: c.y - 24, width: 52, height: 48), color: a.accent)
            }
            g.restoreGState()
            x += w + 18
        }
        return drew
    }
}

// MARK: - 設定 › 通用 › 即時動態（原生分組表單的一個分區）

struct LiveActivitySettingsSection: View {
    @State private var version = 0
    var body: some View {
        Section {
            ForEach(LiveActivityStack.settingApps, id: \.self) { id in
                Toggle(isOn: Binding(
                    get: { _ = version; return LiveActivityStack.enabledSetting(id) },
                    set: { LiveActivityStack.setEnabled($0, id); version += 1 })) {
                    RowLabel(title: AppRegistry.app(id)?.title ?? id, symbol: Self.symbol(id).0, tint: Self.symbol(id).1)
                }
                if id == "messages" {
                    Toggle(isOn: Binding(
                        get: { _ = version; return !UserDefaults.standard.bool(forKey: LiveActivityStack.noPreviewKey) },
                        set: { UserDefaults.standard.set(!$0, forKey: LiveActivityStack.noPreviewKey); version += 1 })) {
                        RowLabel(title: L("la.settings.preview", "显示预览"), subtitle: L("la.settings.preview.short", "关掉时只写「新信息」"), symbol: "eye.fill", tint: .green)
                    }
                    .disabled(!LiveActivityStack.enabledSetting("messages"))
                }
            }
        } header: {
            SectionTitle(title: L("la.settings.header", "实时活动"),
                         info: L("la.settings.footer", "正在进行的事会显示在顶端的胶囊里；按住胶囊可以展开。超过 8 小时会自动结束。"))
        }
    }

    /// 每个 App 那一行的符号（设置行零件：彩色圆角方块）
    static func symbol(_ id: String) -> (String, Color) {
        switch id {
        case "timers": return ("timer", .orange)
        case "alarms": return ("alarm.fill", .orange)
        case "music": return ("music.note", .pink)
        case "messages": return ("message.fill", .green)
        case "facetime": return ("video.fill", .green)
        case "cliotalk": return ("bubble.left.and.text.bubble.right.fill", .purple)
        case "weather": return ("cloud.sun.fill", .blue)
        default: return ("app.fill", .gray)
        }
    }
}
