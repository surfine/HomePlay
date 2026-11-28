// 天氣錶面：照官方 HomeView 的天氣瓷磚——滿版天空照片般的底、左上狀況與高低溫、右上時間、
// 液態玻璃的大溫度、底下四塊玻璃方塊（日落／風速／濕度／AQI）；膠囊住在溫度右邊，眼睛望向天空。
// 沒有資料（沒定位、連不上）：不畫任何數值與「—」，只有天空、雲與玻璃大時間，膠囊在時間下面——錶面永遠是完成的畫面，
// 原因與設定交給設定頁。
// 稿：docs/design-drafts/faces-v3/artifact/engine_tail.js face('天氣')。資料見 WeatherSource.swift。

import AppKit
import CoreText

enum WeatherSky: Hashable {
    case clear, partly, cloudy, rain, snow, fog, storm

    static func of(code: Int) -> WeatherSky {
        switch code {
        case 0, 1: return .clear
        case 2: return .partly
        case 3: return .cloudy
        case 45, 48: return .fog
        case 51...67, 80...82: return .rain
        case 71...77, 85, 86: return .snow
        case 95...99: return .storm
        default: return .partly
        }
    }
    var symbol: (day: String, night: String) {
        switch self {
        case .clear: return ("sun.max.fill", "moon.stars.fill")
        case .partly: return ("cloud.sun.fill", "cloud.moon.fill")
        case .cloudy: return ("cloud.fill", "cloud.fill")
        case .fog: return ("cloud.fog.fill", "cloud.fog.fill")
        case .rain: return ("cloud.rain.fill", "cloud.moon.rain.fill")
        case .snow: return ("cloud.snow.fill", "cloud.snow.fill")
        case .storm: return ("cloud.bolt.rain.fill", "cloud.bolt.rain.fill")
        }
    }
}

private struct WeatherCache {
    var key = ""
    var sky: CGImage?
    var clear: CGImage?
    var frosted: CGImage?
    var minute = -1
    var version = -1
}
nonisolated(unsafe) private var weatherCache = WeatherCache()
/// 靜態層（天空＋狀況/時間文字＋玻璃大溫度＋四格）：分鐘／資料版本／語言／像素比變了才重畫；
/// 膠囊（眼睛）每幀畫在其上。analog 試點證明靜態層只對「靜態部分貴」的錶面值得——weather 的玻璃＋陰影正是。
nonisolated(unsafe) private var weatherStaticCache: (key: String, image: CGImage)?

extension Face {
    static func weatherText(_ code: Int) -> String {   // 2.0: 主畫面的天氣小工具也用
        switch code {
        case 0: return L("weather.cond.clear", "晴")
        case 1: return L("weather.cond.mostlyClear", "大致晴朗")
        case 2: return L("weather.cond.partly", "晴时多云")
        case 3: return L("weather.cond.cloudy", "阴")
        case 45, 48: return L("weather.cond.fog", "雾")
        // 2.0 depth：WMO 代碼照 iOS 天氣的條件名稱分開——凍毛毛雨、凍雨、大雨、大雪、冰雹不再併進「雨」「雪」「雷雨」
        case 51...55: return L("weather.cond.drizzle", "毛毛雨")
        case 56, 57: return L("weather.cond.freezingDrizzle", "冻毛毛雨")
        case 61, 63: return L("weather.cond.rain", "雨")
        case 65, 82: return L("weather.cond.heavyRain", "大雨")
        case 66, 67: return L("weather.cond.freezingRain", "冻雨")
        case 71, 73, 77: return L("weather.cond.snow", "雪")
        case 75: return L("weather.cond.heavySnow", "大雪")
        case 80, 81: return L("weather.cond.showers", "阵雨")
        case 85, 86: return L("weather.cond.snowShowers", "阵雪")
        case 95: return L("weather.cond.storm", "雷雨")
        case 96, 99: return L("weather.cond.hail", "冰雹")
        default: return L("weather.cond.cloudy", "阴")
        }
    }

    static var weatherImperial: Bool { OfficialDemo.on || Locale.current.measurementSystem == .us }   // 第四輪：官方示範是華氏

    /// 第四輪：快照沒有真資料時的示範天氣（--demo-official 照官方 face-weather：舊金山 54°、晴時多雲、高 57 低 49、日落 19:32、風 7 mph、濕度 76%、AQI 21）
    static var demoWeather: WeatherData? {
        if OfficialDemo.on {
            return WeatherData(temp: 12.2, hi: 13.9, lo: 9.4, code: 2, wind: 11.3, humidity: 76, aqi: 21, sunset: "19:32", city: "San Francisco", night: false)   // l10n-ignore：示範城市
        }
        guard Face.demoData else { return nil }
        return WeatherData(temp: 22, hi: 25, lo: 19, code: 2, wind: 11, humidity: 76, aqi: 21, sunset: "17:21", city: L("city.taipeiCity", "台北市"), night: false)
    }

    private static func isNight(_ d: WeatherData?, _ date: Date) -> Bool {
        if let n = d?.night { return n }
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        let mins = (c.hour ?? 12) * 60 + (c.minute ?? 0)
        var setMin = 18 * 60
        if let s = d?.sunset?.split(separator: ":"), s.count == 2, let h = Int(s[0]), let m = Int(s[1]) { setMin = h * 60 + m }
        return mins < 6 * 60 || mins >= setMin
    }

    func renderWeatherFace(_ g: CGContext, _ now: Double) {
        let src = WeatherSource.shared
        src.activate { [weak self] in self?.forceDirty = true }
        // 快照／官方對照（--demo-official）一律用示範資料：否則真實抓取失敗留下的 statusText
        // 會把畫面壓成空狀態，對不到官方 face-weather（54°＋四指標）
        let d: WeatherData? = OfficialDemo.on
            ? Self.demoWeather
            : (src.data ?? (src.statusText == nil ? Self.demoWeather : nil))
        let date = Self.displayDate
        let full = CGRect(x: 0, y: 0, width: 1024, height: 1024)
        let key = "w-static|\(Int(date.timeIntervalSince1970 / 60))|\(src.version)|\(L10n.language.rawValue)|\(Int(renderPixelScale * 100))|\(Self.weatherImperial)|\(HPAccessibility.generation)\(HPAccessibility.reduceTransparency)\(HPAccessibility.increaseContrast)"
        if let c = weatherStaticCache, c.key == key {
            drawUpright(g, c.image, in: full); Face.cacheHits += 1
        } else {
            let sc = renderPixelScale, px = Int((1024 * sc).rounded())
            let img = makeImage(px, px) { c in
                if sc != 1 { c.scaleBy(x: sc, y: sc) }
                self.drawWeatherStatic(c, d, date)
            }
            weatherStaticCache = (key, img)
            drawUpright(g, img, in: full); Face.cacheMisses += 1
        }

        // 膠囊：在溫度右邊（寬約 256）；眼睛的朝向由表情決定，不另畫
        faceEyeLook = CGPoint(x: -5, y: -14); defer { faceEyeLook = nil }   // 望向天空
        let at = d == nil ? CGPoint(x: 512, y: 900) : CGPoint(x: 815, y: 447)
        drawIsland(g, at: at, scale: 256 / (420 * 1.4), liveAt: at, now: now)
    }

    /// 靜態層：天空＋狀況/時間文字＋玻璃大溫度＋底下四格。selftest 拿它驗「快取合成＝直接畫」。
    func drawWeatherStatic(_ g: CGContext, _ d: WeatherData?, _ date: Date) {
        let night = Self.isNight(d, date)
        let sky = WeatherSky.of(code: d?.code ?? 2)
        let imperial = Self.weatherImperial

        // 天空：照狀況與日夜畫一次、快取
        let skyKey = "\(sky)|\(night)"
        if weatherCache.key != skyKey || weatherCache.sky == nil {
            let img = snapshotBackdrop(px: 1024) { c in Self.drawWeatherSky(c, sky, night: night) }
            let clear = snapshotBackdrop(px: 512) { c in Self.drawWeatherSky(c, sky, night: night) }
            let small = snapshotBackdrop(px: 192) { c in Self.drawWeatherSky(c, sky, night: night) }
            weatherCache.key = skyKey; weatherCache.sky = img; weatherCache.clear = clear
            weatherCache.frosted = blurredBackdrop(small, sigma: 10, key: "weather|\(skyKey)")
        }
        drawUpright(g, weatherCache.sky!, in: CGRect(x: 0, y: 0, width: 1024, height: 1024))

        let white = NSColor.white
        func shadowed(_ draw: () -> Void) {
            g.saveGState()
            g.setShadow(offset: CGSize(width: 0, height: -2), blur: 14, color: NSColor(srgbRed: 0.1, green: 0.2, blue: 0.35, alpha: 0.32).cgColor)
            draw(); g.restoreGState()
        }
        let (hh, mm) = Self.hourMinute(date)
        guard let d else {
            // 沒資料：玻璃大時間置中，膠囊在下面（renderWeatherFace）
            let ts = "\(hh):\(mm)", font = FaceType.sf(400, .regular, mono: false)
            var shape = GlyphShape(ts, font: font, kern: -6)
            let ref = GlyphShape("0", font: font).ink.height, b0 = shape.ink
            var k = 300 / max(1, ref)
            if b0.width * k > 860 { k = 860 / b0.width }
            shape = shape.transformed(CGAffineTransform(scaleX: k, y: k))
            shape = shape.moved(512 - shape.ink.midX, 500 - shape.ink.minY)   // 雲在上半，時間落在下面的藍天裡，玻璃讀得出字形
            drawLiquidGlass(g, [shape], key: "weather|\(skyKey)|time|\(ts)", clear: weatherCache.clear, frosted: weatherCache.frosted, params: .weatherTemp)
            return
        }
        func temp(_ v: Double) -> Int { Int((imperial ? v * 9 / 5 + 32 : v).rounded()) }

        // 左上：狀況圖示（多色）＋文字，下一行高低溫
        let symName = night ? sky.symbol.night : sky.symbol.day
        shadowed {
            drawMulticolorSymbol(g, symName, in: CGRect(x: 74, y: 62, width: 82, height: 62))
            let cf = FaceType.sf(48, .medium, mono: false)
            drawLeft(g, Self.clipped(Self.weatherText(d.code), cf, 470), font: cf, x: 164, y: 126, color: white)
            drawLeft(g, String(format: L("weather.hiLo", "高 %d° 低 %d°"), temp(d.hi), temp(d.lo)), font: FaceType.sf(44, .medium, mono: false), x: 78, y: 184, color: white)
            // 右上：時間
            let ts = "\(hh):\(mm)", tf = FaceType.sf(72, .semibold)
            drawLeft(g, ts, font: tf, x: 945 - Self.weatherWidth(ts, tf), y: 164, color: white, kern: -0.8)
        }

        // 大溫度：液態玻璃
        let big = "\(temp(d.temp))°"
        let font = FaceType.sf(400, .regular, mono: false)
        var shape = GlyphShape(big, font: font)
        let ref = GlyphShape("0", font: font).ink.height
        var k = 282 / max(1, ref)
        let b0 = shape.ink
        if b0.width * k > 590 { k = 590 / b0.width }
        shape = shape.transformed(CGAffineTransform(translationX: 84 - b0.minX * k, y: 538).scaledBy(x: k, y: k))
        drawLiquidGlass(g, [shape], key: "weather|\(skyKey)|\(big)", clear: weatherCache.clear, frosted: weatherCache.frosted, params: .weatherTemp)

        // 底下四塊玻璃方塊：同一個圓角（官方磚 50）、同一個內距、同一套字級；讀不到的那一格不畫（不寫「—」）
        let aqiSym = NSImage(systemSymbolName: "aqi.medium", accessibilityDescription: nil) != nil ? "aqi.medium" : "circle.dotted"
        let wind = imperial ? String(format: "%.0f mph", d.wind * 0.621371) : String(format: "%.0f km/h", d.wind)
        let cells: [(sym: String, value: String, label: String)] = [
            d.sunset.map { ("sunset.fill", Self.localTime($0), L("weather.sunset", "日落")) },
            ("wind", wind, L("weather.wind", "风速")),
            ("humidity.fill", String(format: "%.0f%%", d.humidity), L("weather.humidity", "湿度")),
            d.aqi.map { (aqiSym, String(format: "%.0f", $0), "AQI") },
        ].compactMap { $0 }
        let margin: CGFloat = 24, gap: CGFloat = 20, top: CGFloat = 676, bottom: CGFloat = 1000
        let n = CGFloat(cells.count), w = (1024 - 2 * margin - (n - 1) * gap) / n
        let tiles = cells.indices.map { CGRect(x: margin + CGFloat($0) * (w + gap), y: top, width: w, height: bottom - top) }
        let plain = HPAccessibility.reduceTransparency
        if plain {   // 減少透明度：不透明的深色磚
            for r in tiles { g.addPath(continuousRoundedRect(r, radius: HPTokens.Radius.concentric(rect: r))); g.setFillColor(NSColor(white: 0.12, alpha: 0.82).cgColor); g.fillPath() }
        } else {
            drawLiquidGlass(g, tiles.map { GlyphShape(path: continuousRoundedRect($0, radius: HPTokens.Radius.concentric(rect: $0))) },
                            key: "weather|\(skyKey)|tiles|\(cells.count)", clear: weatherCache.clear, frosted: weatherCache.frosted, params: .platter)
        }
        if HPAccessibility.increaseContrast {
            for r in tiles { g.addPath(continuousRoundedRect(r, radius: HPTokens.Radius.concentric(rect: r))); g.setStrokeColor(NSColor(white: 1, alpha: 0.7).cgColor); g.setLineWidth(2); g.strokePath() }
        }
        let vf = FaceType.sf(48, .semibold, mono: false), lf = FaceType.sf(34, .medium, mono: false)
        let soft = white.withAlphaComponent(HPAccessibility.increaseContrast ? 0.9 : 0.72)
        shadowed {
            for (r, c) in zip(tiles, cells) {
                drawSymbol(g, c.sym, in: CGRect(x: r.midX - 40, y: r.minY + 46, width: 80, height: 72), color: white, weight: .medium)
                // 放不下先縮字（最小 0.7 倍，像 iOS 的 minimumScaleFactor），還不夠才加刪節號：中文「下午7:32」不再被截成「下午7:…」
                let fvf = HPType.fitted(c.value, size: vf.pointSize, weight: .semibold, maxWidth: r.width - 32)
                let v = Self.clipped(c.value, fvf, r.width - 32)
                drawLeft(g, v, font: fvf, x: r.midX - Self.weatherWidth(v, fvf) / 2, y: r.minY + 206, color: white)
                let l = Self.clipped(c.label, lf, r.width - 32)
                drawLeft(g, l, font: lf, x: r.midX - Self.weatherWidth(l, lf) / 2, y: r.minY + 260, color: soft)
            }
        }
    }

    /// 只在換分鐘或資料變了才重畫（沒有背景動畫）
    func tickWeatherFace(_ now: Double) -> Bool {
        let minute = Int(Self.displayDate.timeIntervalSince1970 / 60)
        let v = WeatherSource.shared.version
        defer { weatherCache.minute = minute; weatherCache.version = v }
        return minute != weatherCache.minute || v != weatherCache.version
    }

    /// 「HH:mm」→ 介面語言的短時間（英文 7:32 PM、中文 19:32）
    static func localTime(_ hm: String) -> String {
        let v = hm.split(separator: ":").compactMap { Int($0) }
        guard v.count == 2, let d = Calendar.current.date(bySettingHour: v[0], minute: v[1], second: 0, of: Date()) else { return hm }
        return Face.shortTime(d)
    }

    private static func weatherWidth(_ s: String, _ f: NSFont) -> CGFloat {
        CTLineGetTypographicBounds(CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: Typo.attributes(f))), nil, nil, nil)
    }

    /// 多色 SF Symbol（太陽黃、雲白）
    func drawMulticolorSymbol(_ g: CGContext, _ name: String, in r: CGRect) {
        let cfg = NSImage.SymbolConfiguration(pointSize: r.height, weight: .semibold).applying(.preferringMulticolor())
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(cfg) else { return }
        let s = img.size, k = min(r.width / max(1, s.width), r.height / max(1, s.height))
        let dst = CGRect(x: r.midX - s.width * k / 2, y: r.midY - s.height * k / 2, width: s.width * k, height: s.height * k)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: g, flipped: true)
        img.draw(in: dst, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        NSGraphicsContext.restoreGraphicsState()
    }

    // MARK: 天空

    private struct SkyRNG {
        var s: UInt64
        mutating func next() -> CGFloat {
            s = s &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat((s >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
        }
    }

    /// 一團雲：很多柔邊圓疊成，先畫偏暗的底影、再畫偏亮的頂
    private static func cloud(_ c: CGContext, cx: CGFloat, cy: CGFloat, w: CGFloat, h: CGFloat, n: Int, seed: UInt64,
                              light: NSColor, shade: NSColor, alpha: CGFloat) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        func puff(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: NSColor, _ a: CGFloat) {
            let top = col.withAlphaComponent(a).cgColor, zero = col.withAlphaComponent(0).cgColor
            let grad = CGGradient(colorsSpace: cs, colors: [top, col.withAlphaComponent(a * 0.55).cgColor, zero] as CFArray, locations: [0, 0.5, 1])!
            c.drawRadialGradient(grad, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
        }
        for pass in 0..<2 {
            var rng = SkyRNG(s: seed)
            for _ in 0..<n {
                let x = cx + (rng.next() - 0.5) * w
                let edge = 1 - abs(x - cx) / (w / 2)                 // 兩端的團小一點、矮一點
                let y = cy + (rng.next() - 0.5) * h * (0.4 + 0.6 * edge)
                let r = (0.16 + 0.22 * rng.next()) * min(w, h * 2.4) * (0.5 + 0.5 * edge)
                if pass == 0 { puff(x, y + r * 0.25, r * 1.1, shade, alpha * 0.9) } else { puff(x, y - r * 0.3, r * 0.75, light, alpha * 0.6) }
            }
        }
    }

    static func drawWeatherSky(_ c: CGContext, _ sky: WeatherSky, night: Bool) {
        let cs = CGColorSpace(name: CGColorSpace.sRGB)!
        // 底色漸層（上到下）
        let stops: [NSColor]
        if night {
            switch sky {
            case .clear, .partly: stops = [srgb(0x0a1530), srgb(0x16295a), srgb(0x2b4a86)]
            default: stops = [srgb(0x141c2e), srgb(0x232f48), srgb(0x34435f)]
            }
        } else {
            switch sky {
            case .clear: stops = [srgb(0x2468c4), srgb(0x3f86d6), srgb(0x6ea8e6)]
            case .partly: stops = [srgb(0x5d86bb), srgb(0x4a89d3), srgb(0x6aa2de)]
            case .cloudy: stops = [srgb(0x8d9bae), srgb(0x7c8fa8), srgb(0x6f86a4)]
            case .rain: stops = [srgb(0x5c6b7e), srgb(0x56677e), srgb(0x4e6079)]
            case .storm: stops = [srgb(0x3b4658), srgb(0x45536a), srgb(0x3c4b63)]
            case .snow: stops = [srgb(0xaab6c4), srgb(0x9fb0c4), srgb(0x8ea3bd)]
            case .fog: stops = [srgb(0xa3adb8), srgb(0x98a5b3), srgb(0x8997a8)]
            }
        }
        let grad = CGGradient(colorsSpace: cs, colors: stops.map(\.cgColor) as CFArray, locations: [0, 0.5, 1])!
        c.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: 1024), options: [])

        let light: NSColor, shade: NSColor
        if night { light = srgb(0x6a7fae); shade = srgb(0x1b2646) }
        else {
            switch sky {
            case .rain, .storm: light = srgb(0xaab5c3); shade = srgb(0x56657a)
            case .cloudy, .fog: light = srgb(0xe4eaf1); shade = srgb(0x93a3b8)
            default: light = srgb(0xf4f8fc); shade = srgb(0x8aa0bd)
            }
        }
        let a: CGFloat = night ? 0.55 : 1
        switch sky {
        case .clear:
            cloud(c, cx: 760, cy: 180, w: 520, h: 120, n: 10, seed: 3, light: light, shade: shade, alpha: 0.55 * a)
            cloud(c, cx: 230, cy: 420, w: 420, h: 90, n: 8, seed: 5, light: light, shade: shade, alpha: 0.35 * a)
        case .partly:
            // 官方：頂上一整片大積雲、右邊再一條壓在溫度後面
            cloud(c, cx: 420, cy: 90, w: 1300, h: 330, n: 40, seed: 11, light: light, shade: shade, alpha: 0.85 * a)
            cloud(c, cx: 180, cy: 290, w: 520, h: 160, n: 18, seed: 12, light: light, shade: shade, alpha: 0.8 * a)
            cloud(c, cx: 800, cy: 330, w: 560, h: 190, n: 22, seed: 13, light: light, shade: shade, alpha: 0.85 * a)
            cloud(c, cx: 700, cy: 470, w: 520, h: 60, n: 10, seed: 14, light: light, shade: shade, alpha: 0.5 * a)
        case .cloudy, .rain, .storm, .snow, .fog:
            let n = sky == .fog ? 14 : 40
            cloud(c, cx: 512, cy: 150, w: 1400, h: 520, n: n, seed: 21, light: light, shade: shade, alpha: 0.95 * a)
            cloud(c, cx: 512, cy: 520, w: 1300, h: 420, n: n, seed: 22, light: light, shade: shade, alpha: 0.7 * a)
            cloud(c, cx: 512, cy: 860, w: 1300, h: 300, n: n / 2, seed: 23, light: light, shade: shade, alpha: 0.45 * a)
            if sky == .rain || sky == .storm {
                c.saveGState(); c.setLineCap(.round)
                var rng = SkyRNG(s: 77)
                for _ in 0..<(sky == .storm ? 130 : 90) {
                    let x = rng.next() * 1100 - 40, y = rng.next() * 1024, len = 34 + rng.next() * 40
                    c.setStrokeColor(NSColor.white.withAlphaComponent(0.10 + 0.16 * rng.next()).cgColor)
                    c.setLineWidth(2 + rng.next() * 2)
                    c.move(to: CGPoint(x: x, y: y)); c.addLine(to: CGPoint(x: x - len * 0.22, y: y + len)); c.strokePath()
                }
                c.restoreGState()
            }
            if sky == .snow {
                var rng = SkyRNG(s: 99)
                for _ in 0..<70 {
                    let x = rng.next() * 1024, y = rng.next() * 1024, r = 3 + rng.next() * 5
                    c.setFillColor(NSColor.white.withAlphaComponent(0.35 + 0.4 * rng.next()).cgColor)
                    c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
                }
            }
        }
        if night, sky == .clear || sky == .partly {   // 星星
            var rng = SkyRNG(s: 41)
            for _ in 0..<60 {
                let x = rng.next() * 1024, y = rng.next() * 640, r = 1 + rng.next() * 2.2
                c.setFillColor(NSColor.white.withAlphaComponent(0.25 + 0.6 * rng.next()).cgColor)
                c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
        }
    }
}
