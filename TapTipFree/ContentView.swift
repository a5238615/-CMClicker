import SwiftUI
import WebKit
import UIKit
import UserNotifications

// MARK: - 地区数据（省份对应中国移动省级网上营业厅子站）

struct Province: Identifiable, Hashable {
    let name: String
    let code: String
    let cities: [String]
    var id: String { code }
    var homeURL: String { "https://www.\(code).10086.cn/" }
}

let allProvinces: [Province] = [
    Province(name: "北京", code: "bj", cities: ["北京"]),
    Province(name: "天津", code: "tj", cities: ["天津"]),
    Province(name: "河北", code: "he", cities: ["石家庄", "唐山", "秦皇岛", "邯郸", "邢台", "保定", "张家口", "承德", "沧州", "廊坊", "衡水"]),
    Province(name: "山西", code: "sx", cities: ["太原", "大同", "阳泉", "长治", "晋城", "朔州", "晋中", "运城", "忻州", "临汾", "吕梁"]),
    Province(name: "内蒙古", code: "nm", cities: ["呼和浩特", "包头", "乌海", "赤峰", "通辽", "鄂尔多斯", "呼伦贝尔", "巴彦淖尔", "乌兰察布"]),
    Province(name: "辽宁", code: "ln", cities: ["沈阳", "大连", "鞍山", "抚顺", "本溪", "丹东", "锦州", "营口", "阜新", "辽阳", "盘锦", "铁岭", "朝阳", "葫芦岛"]),
    Province(name: "吉林", code: "jl", cities: ["长春", "吉林", "四平", "辽源", "通化", "白山", "松原", "白城", "延边"]),
    Province(name: "黑龙江", code: "hl", cities: ["哈尔滨", "齐齐哈尔", "鸡西", "鹤岗", "双鸭山", "大庆", "伊春", "佳木斯", "七台河", "牡丹江", "黑河", "绥化"]),
    Province(name: "上海", code: "sh", cities: ["上海"]),
    Province(name: "江苏", code: "js", cities: ["南京", "无锡", "徐州", "常州", "苏州", "南通", "连云港", "淮安", "盐城", "扬州", "镇江", "泰州", "宿迁"]),
    Province(name: "浙江", code: "zj", cities: ["杭州", "宁波", "温州", "嘉兴", "湖州", "绍兴", "金华", "衢州", "舟山", "台州", "丽水"]),
    Province(name: "安徽", code: "ah", cities: ["合肥", "芜湖", "蚌埠", "淮南", "马鞍山", "淮北", "铜陵", "安庆", "黄山", "滁州", "阜阳", "宿州", "六安", "亳州", "池州", "宣城"]),
    Province(name: "福建", code: "fj", cities: ["福州", "厦门", "莆田", "三明", "泉州", "漳州", "南平", "龙岩", "宁德"]),
    Province(name: "江西", code: "jx", cities: ["南昌", "景德镇", "萍乡", "九江", "新余", "鹰潭", "赣州", "吉安", "宜春", "抚州", "上饶"]),
    Province(name: "山东", code: "sd", cities: ["济南", "青岛", "淄博", "枣庄", "东营", "烟台", "潍坊", "济宁", "泰安", "威海", "日照", "临沂", "德州", "聊城", "滨州", "菏泽"]),
    Province(name: "河南", code: "ha", cities: ["郑州", "开封", "洛阳", "平顶山", "安阳", "鹤壁", "新乡", "焦作", "濮阳", "许昌", "漯河", "三门峡", "南阳", "商丘", "信阳", "周口", "驻马店"]),
    Province(name: "湖北", code: "hb", cities: ["武汉", "黄石", "十堰", "宜昌", "襄阳", "鄂州", "荆门", "孝感", "荆州", "黄冈", "咸宁", "随州", "恩施", "仙桃", "潜江", "天门", "神农架"]),
    Province(name: "湖南", code: "hn", cities: ["长沙", "株洲", "湘潭", "衡阳", "邵阳", "岳阳", "常德", "张家界", "益阳", "郴州", "永州", "怀化", "娄底", "湘西"]),
    Province(name: "广东", code: "gd", cities: ["广州", "韶关", "深圳", "珠海", "汕头", "佛山", "江门", "湛江", "茂名", "肇庆", "惠州", "梅州", "汕尾", "河源", "阳江", "清远", "东莞", "中山", "潮州", "揭阳", "云浮"]),
    Province(name: "广西", code: "gx", cities: ["南宁", "柳州", "桂林", "梧州", "北海", "防城港", "钦州", "贵港", "玉林", "百色", "贺州", "河池", "来宾", "崇左"]),
    Province(name: "海南", code: "hi", cities: ["海口", "三亚", "三沙", "儋州"]),
    Province(name: "重庆", code: "cq", cities: ["重庆"]),
    Province(name: "四川", code: "sc", cities: ["成都", "自贡", "攀枝花", "泸州", "德阳", "绵阳", "广元", "遂宁", "内江", "乐山", "南充", "眉山", "宜宾", "广安", "达州", "雅安", "巴中", "资阳"]),
    Province(name: "贵州", code: "gz", cities: ["贵阳", "六盘水", "遵义", "安顺", "毕节", "铜仁", "黔西南", "黔东南", "黔南"]),
    Province(name: "云南", code: "yn", cities: ["昆明", "曲靖", "玉溪", "保山", "昭通", "丽江", "普洱", "临沧", "楚雄", "红河", "文山", "西双版纳", "大理", "德宏", "怒江", "迪庆"]),
    Province(name: "西藏", code: "xz", cities: ["拉萨", "日喀则", "昌都", "林芝", "山南", "那曲", "阿里"]),
    Province(name: "陕西", code: "sn", cities: ["西安", "铜川", "宝鸡", "咸阳", "渭南", "延安", "汉中", "榆林", "安康", "商洛"]),
    Province(name: "甘肃", code: "gs", cities: ["兰州", "嘉峪关", "金昌", "白银", "天水", "武威", "张掖", "平凉", "酒泉", "庆阳", "定西", "陇南"]),
    Province(name: "青海", code: "qh", cities: ["西宁", "海东", "海北", "黄南", "海南", "果洛", "玉树", "海西"]),
    Province(name: "宁夏", code: "nx", cities: ["银川", "石嘴山", "吴忠", "固原", "中卫"]),
    Province(name: "新疆", code: "xj", cities: ["乌鲁木齐", "克拉玛依", "吐鲁番", "哈密", "昌吉", "博尔塔拉", "巴音郭楞", "阿克苏", "克孜勒苏", "喀什", "和田", "伊犁", "塔城", "阿勒泰"])
]

// MARK: - 号码类型

enum NumberType: String, CaseIterable, Identifiable {
    case all = "全部号码"
    case normal = "普通号码"
    case premium188 = "188靓号"
    case aaaa = "AAAA豹子"
    case aaa = "AAA豹子"
    case aabb = "AABB"
    case abab = "ABAB"
    case abba = "ABBA"
    case aaab = "AAAB/ABBB"
    case abcd = "ABCD顺子"
    case abcabc = "ABCABC"
    case birthday = "生日尾号"
    case lucky68 = "含6/8"
    case no4 = "不含4"

    var id: String { rawValue }
}

let mobilePrefixes = ["全部号段", "134", "135", "136", "137", "138", "139", "147", "150", "151", "152", "157", "158", "159", "172", "178", "182", "183", "184", "187", "188", "195", "197", "198"]

// MARK: - 号码分析

enum NumberAnalyzer {
    static func digitsOnly(_ value: String) -> String {
        value.filter { $0.isNumber }
    }

    static func isValidMobile(_ value: String) -> Bool {
        let number = digitsOnly(value)
        guard number.count == 11, number.hasPrefix("1") else { return false }
        let second = Array(number)[1]
        return second >= "3" && second <= "9"
    }

    static func formatted(_ value: String) -> String {
        let number = digitsOnly(value)
        guard number.count == 11 else { return value }
        let chars = Array(number)
        return String(chars[0..<3]) + " " + String(chars[3..<7]) + " " + String(chars[7..<11])
    }

    static func tail(_ number: String, _ count: Int) -> String {
        String(digitsOnly(number).suffix(count))
    }

    private static func isSequential(_ value: String) -> Bool {
        let digits = value.compactMap { Int(String($0)) }
        guard digits.count >= 3 else { return false }
        let ascending = zip(digits, digits.dropFirst()).allSatisfy { pair in pair.1 - pair.0 == 1 }
        let descending = zip(digits, digits.dropFirst()).allSatisfy { pair in pair.0 - pair.1 == 1 }
        return ascending || descending
    }

    private static func longestRun(_ value: String) -> Int {
        var best = 1
        var current = 1
        let chars = Array(value)
        guard chars.count > 1 else { return chars.count }
        for index in 1..<chars.count {
            if chars[index] == chars[index - 1] {
                current += 1
                best = max(best, current)
            } else {
                current = 1
            }
        }
        return best
    }

    static func tags(for rawNumber: String) -> [String] {
        let number = digitsOnly(rawNumber)
        guard number.count == 11 else { return [] }
        let tail4 = tail(number, 4)
        let tail6 = tail(number, 6)
        let chars = Array(tail4)
        var result: [String] = []

        if number.hasPrefix("188") { result.append("188靓号") }
        if Set(chars).count == 1 {
            result.append("AAAA豹子")
        } else if longestRun(tail4) >= 3 {
            result.append("AAA豹子")
        }
        if chars.count == 4 {
            if chars[0] == chars[1], chars[2] == chars[3], chars[0] != chars[2] {
                result.append("AABB")
            }
            if chars[0] == chars[2], chars[1] == chars[3], chars[0] != chars[1] {
                result.append("ABAB")
            }
            if chars[0] == chars[3], chars[1] == chars[2], chars[0] != chars[1] {
                result.append("ABBA")
            }
            let aaab = chars[0] == chars[1] && chars[1] == chars[2] && chars[2] != chars[3]
            let abbb = chars[1] == chars[2] && chars[2] == chars[3] && chars[0] != chars[1]
            if aaab || abbb { result.append("AAAB/ABBB") }
            if isSequential(tail4) { result.append("ABCD顺子") }
        }
        if tail6.count == 6 {
            let six = Array(tail6)
            if six[0] == six[3], six[1] == six[4], six[2] == six[5] {
                result.append("ABCABC")
            }
        }
        if isBirthdayTail(tail4) { result.append("生日尾号") }
        if tail4.contains("6") || tail4.contains("8") { result.append("含6/8") }
        if !number.contains("4") { result.append("不含4") }
        if result.isEmpty || result == ["不含4"] || result == ["含6/8"] || result == ["含6/8", "不含4"] {
            result.insert("普通号码", at: 0)
        }
        return result
    }

    static func isBirthdayTail(_ tail4: String) -> Bool {
        guard tail4.count == 4, let month = Int(tail4.prefix(2)), let day = Int(tail4.suffix(2)) else {
            return false
        }
        return (1...12).contains(month) && (1...31).contains(day)
    }

    static func score(for rawNumber: String) -> Int {
        let number = digitsOnly(rawNumber)
        guard number.count == 11 else { return 0 }
        let tags = tags(for: number)
        var score = 10
        if tags.contains("AAAA豹子") { score = max(score, 100) }
        if tags.contains("AAA豹子") { score = max(score, 82) }
        if tags.contains("ABCD顺子") { score = max(score, 78) }
        if tags.contains("ABCABC") { score = max(score, 74) }
        if tags.contains("AABB") || tags.contains("ABAB") || tags.contains("ABBA") {
            score = max(score, 70)
        }
        if tags.contains("AAAB/ABBB") { score = max(score, 66) }
        if tags.contains("188靓号") { score += 8 }
        if number.contains("888") || number.contains("666") { score += 6 }
        if tail(number, 4).contains("68") || tail(number, 4).contains("86") { score += 4 }
        if !number.contains("4") { score += 3 }
        return min(score, 100)
    }

    static func matchesType(_ rawNumber: String, type: NumberType) -> Bool {
        if type == .all { return true }
        return tags(for: rawNumber).contains(type.rawValue)
    }

    static func extractNumbers(from text: String) -> [String] {
        let pattern = #"1[3-9](?:[\s\-]?\d){9}"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let range = NSRange(text.startIndex..., in: text)
        var seen = Set<String>()
        var result: [String] = []
        for match in regex.matches(in: text, range: range) {
            guard let matchRange = Range(match.range, in: text) else { continue }
            let number = digitsOnly(String(text[matchRange]))
            if isValidMobile(number), !seen.contains(number) {
                seen.insert(number)
                result.append(number)
            }
        }
        return result
    }
}

struct ScannedNumber: Decodable {
    let number: String
    let info: String
}

// MARK: - 扫号状态与网页控制

final class ScanStore: NSObject, ObservableObject, WKNavigationDelegate {
    @Published var selectedTab = 0
    @Published var provinceCode: String { didSet { saveSettings() } }
    @Published var city: String { didSet { saveSettings() } }
    @Published var customCity: String { didSet { saveSettings() } }
    @Published var numberTypeRaw: String { didSet { saveSettings() } }
    @Published var prefix: String { didSet { saveSettings() } }
    @Published var keyword: String { didSet { saveSettings() } }
    @Published var includeDigits: String { didSet { saveSettings() } }
    @Published var excludeDigits: String { didSet { saveSettings() } }
    @Published var minScore: Double { didSet { saveSettings() } }
    @Published var exclude4: Bool { didSet { saveSettings() } }

    /// 扫号间隔，默认 1 秒。
    @Published var scanInterval: Double { didSet { saveSettings() } }
    /// 每轮扫号后自动点击官方页的“换一批/刷新号码”，以便扫到新号码。
    @Published var autoChangeBatch: Bool { didSet { saveSettings() } }
    /// 每轮扫号前整页刷新（默认关；整页刷新较慢且更容易触发官方风控）。
    @Published var autoReloadPage: Bool { didSet { saveSettings() } }
    @Published var stopOnHit: Bool { didSet { saveSettings() } }
    @Published var autoLocateOnHit: Bool { didSet { saveSettings() } }
    @Published var autoFavoriteOnHit: Bool { didSet { saveSettings() } }
    @Published var notifyOnHit: Bool { didSet { saveSettings() } }
    @Published var desktopMode: Bool { didSet { saveSettings() } }
    /// 抓包页面（湖北靓号专区）搜索模式：精确 / 模糊。
    @Published var searchMode: String { didSet { saveSettings() } }
    @Published var preFeeRange: String { didSet { saveSettings() } }
    @Published var lowConsumRange: String { didSet { saveSettings() } }
    /// 自动删除分数低于最低评分的号码（收藏的号码保留）。
    @Published var removeLowScore: Bool { didSet { saveSettings() } }
    /// 全省归属扫号：轮流切换省内各地市扫号。
    @Published var provinceWide: Bool { didSet { saveSettings() } }
    @Published var currentScanCity = ""
    /// 号码在抓包页面上显示的附加信息（预存/保底/吉祥号等）。
    @Published var numberInfo: [String: String] = [:]

    @Published var isScanning = false
    @Published var scanCount = 0
    @Published var lastScanDate: Date?
    @Published var status = "先选地区和号码类型，再打开官方选号页，点“开始扫号”。"
    @Published var results: [String] = []
    @Published var favorites: [String] = []
    @Published var address = ""
    @Published var pageTitle = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var selectedNumber: String?
    @Published var pendingOrderNumber: String?
    @Published var showImport = false

    let webView: WKWebView
    private var timer: Timer?
    private var scanInProgress = false
    private var seenMatched = Set<String>()

    var province: Province {
        allProvinces.first { $0.code == provinceCode } ?? allProvinces[16]
    }

    var effectiveCity: String {
        let custom = customCity.trimmingCharacters(in: .whitespacesAndNewlines)
        return custom.isEmpty ? city : custom
    }

    var numberType: NumberType {
        NumberType(rawValue: numberTypeRaw) ?? .all
    }

    /// 当前扫号地市：全省模式下为轮扫到的地市，否则为所选城市。
    var scanCity: String {
        if provinceWide {
            return currentScanCity.isEmpty ? (province.cities.first ?? effectiveCity) : currentScanCity
        }
        return effectiveCity
    }

    var regionLabel: String {
        provinceWide ? "\(province.name)全省（当前 \(scanCity)）" : "\(province.name)·\(effectiveCity)"
    }

    /// 全省轮扫需要切换地市，间隔最快 2 秒；单地市最快 0.1 秒。
    var effectiveScanInterval: Double {
        provinceWide ? max(scanInterval, 2.0) : max(scanInterval, 0.1)
    }

    var lowScoreCount: Int {
        results.filter { NumberAnalyzer.score(for: $0) < Int(minScore) && !favorites.contains($0) }.count
    }

    /// 删除分数低于最低评分的号码，收藏的号码保留。
    func removeLowScoreNumbers() {
        let before = results.count
        results.removeAll { NumberAnalyzer.score(for: $0) < Int(minScore) && !favorites.contains($0) }
        let removed = before - results.count
        UserDefaults.standard.set(results, forKey: "lastResults")
        status = removed > 0
            ? "已删除 \(removed) 个低于 \(Int(minScore)) 分的号码（收藏的保留），剩余 \(results.count) 个。"
            : "没有低于 \(Int(minScore)) 分的号码可删除。可先调高最低评分。"
    }

    var matchedResults: [String] {
        results.filter { matchesFilters($0) }
            .sorted { NumberAnalyzer.score(for: $0) > NumberAnalyzer.score(for: $1) }
    }

    override init() {
        let defaults = UserDefaults.standard
        provinceCode = defaults.string(forKey: "provinceCode") ?? "hb"
        city = defaults.string(forKey: "city") ?? "武汉"
        customCity = defaults.string(forKey: "customCity") ?? ""
        numberTypeRaw = defaults.string(forKey: "numberTypeRaw") ?? NumberType.all.rawValue
        prefix = defaults.string(forKey: "prefix") ?? "全部号段"
        keyword = defaults.string(forKey: "keyword") ?? ""
        includeDigits = defaults.string(forKey: "includeDigits") ?? ""
        excludeDigits = defaults.string(forKey: "excludeDigits") ?? ""
        minScore = defaults.double(forKey: "minScore")
        exclude4 = defaults.bool(forKey: "exclude4")
        let savedInterval = defaults.double(forKey: "scanInterval")
        scanInterval = savedInterval >= 0.1 ? savedInterval : 1.0
        autoChangeBatch = defaults.object(forKey: "autoChangeBatch") == nil ? true : defaults.bool(forKey: "autoChangeBatch")
        autoReloadPage = defaults.bool(forKey: "autoReloadPage")
        stopOnHit = defaults.object(forKey: "stopOnHit") == nil ? true : defaults.bool(forKey: "stopOnHit")
        autoLocateOnHit = defaults.object(forKey: "autoLocateOnHit") == nil ? true : defaults.bool(forKey: "autoLocateOnHit")
        autoFavoriteOnHit = defaults.object(forKey: "autoFavoriteOnHit") == nil ? true : defaults.bool(forKey: "autoFavoriteOnHit")
        notifyOnHit = defaults.object(forKey: "notifyOnHit") == nil ? true : defaults.bool(forKey: "notifyOnHit")
        desktopMode = defaults.bool(forKey: "desktopMode")
        searchMode = defaults.string(forKey: "searchMode") ?? "精确"
        preFeeRange = defaults.string(forKey: "preFeeRange") ?? "全部"
        lowConsumRange = defaults.string(forKey: "lowConsumRange") ?? "全部"
        removeLowScore = defaults.bool(forKey: "removeLowScore")
        provinceWide = defaults.bool(forKey: "provinceWide")
        favorites = defaults.stringArray(forKey: "favorites") ?? []
        results = defaults.stringArray(forKey: "lastResults") ?? []

        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        // 使用持久化网站数据：官方站登录状态、Cookie 在关掉 App 后仍保留。
        configuration.websiteDataStore = WKWebsiteDataStore.default()
        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        applyUserAgent()
        address = Self.capturedPageURL
        load(address)
    }

    private func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(provinceCode, forKey: "provinceCode")
        defaults.set(city, forKey: "city")
        defaults.set(customCity, forKey: "customCity")
        defaults.set(numberTypeRaw, forKey: "numberTypeRaw")
        defaults.set(prefix, forKey: "prefix")
        defaults.set(keyword, forKey: "keyword")
        defaults.set(includeDigits, forKey: "includeDigits")
        defaults.set(excludeDigits, forKey: "excludeDigits")
        defaults.set(minScore, forKey: "minScore")
        defaults.set(exclude4, forKey: "exclude4")
        defaults.set(scanInterval, forKey: "scanInterval")
        defaults.set(autoChangeBatch, forKey: "autoChangeBatch")
        defaults.set(autoReloadPage, forKey: "autoReloadPage")
        defaults.set(stopOnHit, forKey: "stopOnHit")
        defaults.set(autoLocateOnHit, forKey: "autoLocateOnHit")
        defaults.set(autoFavoriteOnHit, forKey: "autoFavoriteOnHit")
        defaults.set(notifyOnHit, forKey: "notifyOnHit")
        defaults.set(desktopMode, forKey: "desktopMode")
        defaults.set(searchMode, forKey: "searchMode")
        defaults.set(preFeeRange, forKey: "preFeeRange")
        defaults.set(lowConsumRange, forKey: "lowConsumRange")
        defaults.set(removeLowScore, forKey: "removeLowScore")
        defaults.set(provinceWide, forKey: "provinceWide")
    }

    func matchesFilters(_ number: String) -> Bool {
        guard NumberAnalyzer.matchesType(number, type: numberType) else { return false }
        if prefix != "全部号段", !number.hasPrefix(prefix) { return false }
        let key = NumberAnalyzer.digitsOnly(keyword)
        if !key.isEmpty, !number.contains(key) { return false }
        for digit in NumberAnalyzer.digitsOnly(includeDigits) {
            if !number.contains(digit) { return false }
        }
        for digit in NumberAnalyzer.digitsOnly(excludeDigits) {
            if number.contains(digit) { return false }
        }
        if exclude4, number.contains("4") { return false }
        if NumberAnalyzer.score(for: number) < Int(minScore) { return false }
        return true
    }

    // MARK: 网页导航

    func applyUserAgent() {
        if desktopMode {
            webView.customUserAgent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Safari/605.1.15"
        } else {
            webView.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        }
    }

    func load(_ rawValue: String) {
        var value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        if !value.lowercased().hasPrefix("http://"), !value.lowercased().hasPrefix("https://") {
            value = "https://" + value
        }
        guard let url = URL(string: value) else {
            status = "网址不正确。"
            return
        }
        address = value
        webView.load(URLRequest(url: url))
        status = "正在打开官方页面…"
    }

    /// 用户抓包的湖北移动靓号专区页面。接口参数与返回均为加密数据，
    /// 由官方页面 JS 处理加密与登录，App 只做页面自动化与号码提取。
    static let capturedPageURL = "https://wap.hb.10086.cn/wapres/wap-h5/prettynumber/prettynumberTempCenter.html?sourceType=share"

    func openCapturedPage() {
        provinceCode = "hb"
        selectedTab = 1
        load(Self.capturedPageURL)
        status = "已打开抓包的湖北靓号专区页面。如需登录，请在页面内登录；登录后点“应用筛选到页面”，再开始扫号。"
    }

    func applyFiltersToCapturedPage() {
        selectedTab = 1
        let typeLabels: [String]
        switch numberType {
        case .all: typeLabels = ["全部"]
        case .normal: typeLabels = ["普通"]
        case .premium188: typeLabels = ["188"]
        case .aaaa: typeLabels = ["AAAA", "四连", "豹子"]
        case .aaa: typeLabels = ["AAA", "三连", "豹子"]
        case .aabb: typeLabels = ["AABB"]
        case .abab: typeLabels = ["ABAB"]
        case .abba: typeLabels = ["ABBA"]
        case .aaab: typeLabels = ["AAAB", "ABBB"]
        case .abcd: typeLabels = ["顺子", "ABCD"]
        case .abcabc: typeLabels = ["ABCABC"]
        case .birthday: typeLabels = ["生日"]
        case .lucky68: typeLabels = ["吉祥"]
        case .no4: typeLabels = ["不含4", "无4"]
        }
        let script = Self.applyFiltersScript(
            city: scanCity,
            typeLabels: typeLabels,
            searchMode: searchMode,
            keyword: NumberAnalyzer.digitsOnly(keyword),
            preFeeRange: preFeeRange,
            lowConsumRange: lowConsumRange
        )
        webView.evaluateJavaScript(script) { [weak self] value, _ in
            DispatchQueue.main.async {
                let result = value as? String ?? ""
                self?.status = result.isEmpty
                    ? "已尝试把地区/类型/搜索应用到抓包页面，请确认页面筛选无误后开始扫号。"
                    : result
            }
        }
    }

    func openOfficialHome() {
        selectedTab = 1
        load(province.homeURL)
        status = "已打开\(province.name)移动官方站。请进入“选号入网/188靓号”，选好\(effectiveCity)后开始扫号。"
    }

    func reloadPage() {
        if webView.url == nil {
            load(address)
        } else {
            webView.reloadFromOrigin()
        }
        status = "正在刷新官方页面…"
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.address = webView.url?.absoluteString ?? self.address
            self.pageTitle = webView.title ?? ""
            self.canGoBack = webView.canGoBack
            self.canGoForward = webView.canGoForward
        }
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url,
           let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "data", "blob"].contains(scheme) {
            // 支付等外部 App 跳转（支付宝/微信等）交给系统打开。
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func clearWebsiteData() {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types, modifiedSince: Date(timeIntervalSince1970: 0)) { [weak self] in
            DispatchQueue.main.async {
                self?.status = "已清除官方站登录状态和 Cookie。"
                self?.reloadPage()
            }
        }
    }

    // MARK: 扫号

    func startScanning() {
        guard !isScanning else { return }
        if notifyOnHit {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        }
        isScanning = true
        scanCount = 0
        seenMatched = Set(matchedResults)
        status = "扫号中：每 \(formatInterval(effectiveScanInterval)) 扫一次，地区 \(regionLabel)，类型 \(numberType.rawValue)。"
        scanOnce()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: effectiveScanInterval, repeats: true) { [weak self] _ in
            self?.scanOnce()
        }
    }

    func stopScanning(reason: String? = nil) {
        timer?.invalidate()
        timer = nil
        isScanning = false
        if let reason {
            status = reason
        }
    }

    func formatInterval(_ value: Double) -> String {
        if value == floor(value) {
            return "\(Int(value)) 秒"
        }
        return String(format: "%.2f 秒", value)
    }

    func scanOnce() {
        guard !scanInProgress else { return }
        if autoReloadPage, isScanning {
            scanInProgress = true
            webView.reload()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
                guard let self else { return }
                self.scanInProgress = false
                self.scanDOM()
            }
        } else {
            scanDOM()
        }
    }

    private func scanDOM() {
        guard !scanInProgress else { return }
        scanInProgress = true
        webView.evaluateJavaScript(Self.scanScript) { [weak self] value, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.scanInProgress = false
                if let error {
                    self.status = "扫号失败：\(error.localizedDescription)。请确认已进入官方选号页。"
                    return
                }
                var found: [String] = []
                if let json = value as? String,
                   let data = json.data(using: .utf8),
                   let decoded = try? JSONDecoder().decode([ScannedNumber].self, from: data) {
                    for item in decoded where NumberAnalyzer.isValidMobile(item.number) {
                        found.append(item.number)
                        if !item.info.isEmpty {
                            self.numberInfo[item.number] = item.info
                        }
                    }
                }
                self.handleFound(found)
            }
        }
    }

    private func handleFound(_ found: [String]) {
        scanCount += 1
        lastScanDate = Date()
        if !found.isEmpty {
            var merged = found
            for number in results where !merged.contains(number) {
                merged.append(number)
            }
            if removeLowScore {
                merged.removeAll { NumberAnalyzer.score(for: $0) < Int(minScore) && !favorites.contains($0) }
            }
            results = Array(merged.prefix(500))
            UserDefaults.standard.set(results, forKey: "lastResults")
        }

        let matched = matchedResults
        let newMatched = matched.filter { !seenMatched.contains($0) }
        seenMatched.formUnion(matched)

        if let hit = newMatched.first {
            if autoFavoriteOnHit {
                for number in newMatched where !favorites.contains(number) {
                    favorites.insert(number, at: 0)
                }
                saveFavorites()
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            if notifyOnHit {
                sendHitNotification(number: hit, count: newMatched.count)
            }
            selectedNumber = hit
            let message = "命中 \(newMatched.count) 个号码：\(NumberAnalyzer.formatted(hit))（\(NumberAnalyzer.tags(for: hit).joined(separator: "、"))）。已收藏，可去官方页下单。"
            if stopOnHit {
                stopScanning(reason: message)
            } else {
                status = message + " 继续扫号中…"
            }
            if autoLocateOnHit {
                selectedTab = 1
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                    self?.locateNumber(hit, clickBuy: false)
                }
            }
            return
        }

        if found.isEmpty {
            status = "第 \(scanCount) 次扫号：本页未扫到号码。请先在官方页进入“选号入网/188靓号”并选好地区。"
        } else {
            status = "第 \(scanCount) 次扫号：本页 \(found.count) 个号码，累计 \(results.count) 个，命中条件 \(matched.count) 个。"
        }

        if isScanning, autoChangeBatch {
            clickChangeBatch()
        }
    }

    private func sendHitNotification(number: String, count: Int) {
        let content = UNMutableNotificationContent()
        content.title = "扫号命中"
        content.body = "命中 \(count) 个号码：\(NumberAnalyzer.formatted(number))，打开 App 去官方页下单。"
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    func importNumbers(from text: String) {
        let found = NumberAnalyzer.extractNumbers(from: text)
        guard !found.isEmpty else {
            status = "没有识别到 11 位手机号。"
            return
        }
        var merged = found
        for number in results where !merged.contains(number) {
            merged.append(number)
        }
        if removeLowScore {
            merged.removeAll { NumberAnalyzer.score(for: $0) < Int(minScore) && !favorites.contains($0) }
        }
        results = Array(merged.prefix(500))
        UserDefaults.standard.set(results, forKey: "lastResults")
        status = "已导入 \(found.count) 个号码，命中条件 \(matchedResults.count) 个。"
    }

    func clearResults() {
        results = []
        seenMatched = []
        UserDefaults.standard.removeObject(forKey: "lastResults")
        status = "已清空扫号结果。"
    }

    // MARK: 收藏与下单定位

    func toggleFavorite(_ number: String) {
        if favorites.contains(number) {
            favorites.removeAll { $0 == number }
        } else {
            favorites.insert(number, at: 0)
        }
        saveFavorites()
    }

    private func saveFavorites() {
        UserDefaults.standard.set(favorites, forKey: "favorites")
    }

    func copyNumber(_ number: String) {
        UIPasteboard.general.string = number
        status = "已复制号码 \(NumberAnalyzer.formatted(number))。"
    }

    func requestOrder(_ number: String) {
        pendingOrderNumber = number
    }

    func confirmOrder() {
        guard let number = pendingOrderNumber else { return }
        pendingOrderNumber = nil
        selectedNumber = number
        selectedTab = 1
        status = "正在官方页定位 \(NumberAnalyzer.formatted(number)) 的购买入口…验证码、实名和支付请在官方页本人完成。"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            self?.locateNumber(number, clickBuy: true)
        }
    }

    func locateNumber(_ number: String, clickBuy: Bool) {
        let script = Self.locateScript(number: number, clickBuy: clickBuy)
        webView.evaluateJavaScript(script) { [weak self] value, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let result = value as? String ?? ""
                switch result {
                case "clicked":
                    self.status = "已点击官方页的购买入口。请按官方流程选套餐、填入网/配送信息并提交订单。"
                case "located":
                    self.status = clickBuy
                        ? "已定位并高亮号码，但没找到旁边的购买按钮，请直接点页面上的“购买/立即购买”。"
                        : "已定位并高亮命中号码。确认无误后点“去下单”。"
                default:
                    self.status = "当前官方页没找到该号码，可能已被选走或页面已换批。请重新扫号或在官方页搜索后四位 \(NumberAnalyzer.tail(number, 4))。"
                }
            }
        }
    }

    func openNumberEntry() {
        selectedTab = 1
        clickByTexts(["选号入网", "188靓号", "普通号码", "号码旗舰店", "选号"],
                     success: "已尝试进入官方选号入口。若页面没跳转，请手动点“选号入网”。",
                     failure: "当前页没找到“选号入网”入口，请在官方首页手动进入。")
    }

    func locateCity() {
        selectedTab = 1
        clickByTexts([effectiveCity],
                     success: "已尝试在官方页选择地区：\(effectiveCity)。请确认页面地区无误。",
                     failure: "当前页没找到“\(effectiveCity)”选项，请在官方页手动选择地区。")
    }

    private func clickChangeBatch() {
        // 全省归属扫号：轮流切换省内地市，再重新搜索。
        if provinceWide {
            let cities = province.cities
            guard !cities.isEmpty else { return }
            let currentIndex = cities.firstIndex(of: scanCity) ?? -1
            let nextCity = cities[(currentIndex + 1) % cities.count]
            currentScanCity = nextCity
            let script = Self.switchCityScript(city: nextCity)
            webView.evaluateJavaScript(script) { [weak self] _, _ in
                guard let self, self.isScanning else { return }
                self.status = "全省轮扫中：已切换到 \(nextCity)，继续扫号…"
            }
            return
        }
        // 抓包页面靠点击“搜索”重新调用 initNums 刷号码；其他页面找换一批类按钮。
        let script = """
        (function(){
          var searchBtn=document.querySelector('.search-btn');
          if(document.querySelector('#num_div')&&searchBtn){searchBtn.click();return 'search';}
          return '';
        })()
        """
        webView.evaluateJavaScript(script) { [weak self] value, _ in
            let result = value as? String ?? ""
            if result.isEmpty {
                let fallback = Self.clickTextScript(texts: ["换一批", "换一换", "刷新号码", "刷新", "下一页", "更多号码"])
                self?.webView.evaluateJavaScript(fallback) { _, _ in }
            }
        }
    }

    static func switchCityScript(city: String) -> String {
        return """
        (function(){
          var city=\(jsLiteral(city));
          function clickText(selector,text){
            var items=Array.prototype.slice.call(document.querySelectorAll(selector));
            for(var i=0;i<items.length;i++){
              var t=(items[i].innerText||items[i].textContent||'').replace(/\\s+/g,'');
              if(t===text||t.indexOf(text)>=0){items[i].click();return true;}
            }
            return false;
          }
          var district=document.querySelector('.changeDistrict');
          if(district){district.click();}
          setTimeout(function(){
            // 页面若有“全省/全部地区”选项优先选它，否则选轮扫地市。
            if(!clickText('#Address_div li','全省')&&!clickText('#Address_div li','全部地区')){
              clickText('#Address_div li',city);
            }
            var confirm=document.querySelector('#cityRegion');
            if(confirm){confirm.click();}
            setTimeout(function(){
              var searchBtn=document.querySelector('.search-btn');
              if(searchBtn){searchBtn.click();}
            },600);
          },500);
          return city;
        })()
        """
    }

    private func clickByTexts(_ texts: [String], success: String, failure: String) {
        let script = Self.clickTextScript(texts: texts)
        webView.evaluateJavaScript(script) { [weak self] value, _ in
            DispatchQueue.main.async {
                let clicked = (value as? String) ?? ""
                self?.status = clicked.isEmpty ? failure : success
            }
        }
    }

    // MARK: 注入脚本（只读扫描 + 高亮定位，不绕过验证码、不自动提交订单）

    private static func jsLiteral(_ value: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: [value]),
           let json = String(data: data, encoding: .utf8) {
            return String(json.dropFirst().dropLast())
        }
        return "\"\""
    }

    static let scanScript = """
    (function(){
      var out=[],seen={};
      function add(number,info){
        number=(number||'').replace(/\\D/g,'');
        if(number.length===11&&!seen[number]){
          seen[number]=1;
          out.push({number:number,info:(info||'').replace(/\\s+/g,' ').trim().slice(0,80)});
        }
      }
      var cards=document.querySelectorAll('#num_div .qry-numdiv');
      cards.forEach(function(card){
        var numEl=card.querySelector('.number-num');
        var number=numEl?(numEl.innerText||numEl.textContent||''):'';
        var info=(card.innerText||'').replace(number,'');
        add(number,info);
      });
      if(!out.length){
        var text=document.body?(document.body.innerText||''):'';
        var re=/1[3-9](?:[\\s\\-]?\\d){9}/g;
        var matched=text.match(re)||[];
        matched.forEach(function(item){add(item,'');});
      }
      return JSON.stringify(out);
    })()
    """

    static func clickTextScript(texts: [String]) -> String {
        let list = texts.map { jsLiteral($0) }.joined(separator: ",")
        return """
        (function(){
          var targets=[\(list)];
          function visible(el){
            var r=el.getBoundingClientRect();
            var s=window.getComputedStyle(el);
            return r.width>0&&r.height>0&&s.display!=='none'&&s.visibility!=='hidden';
          }
          var candidates=Array.prototype.slice.call(document.querySelectorAll('a,button,li,span,div,input'));
          for(var t=0;t<targets.length;t++){
            var best=null,bestLength=100000;
            candidates.forEach(function(el){
              if(!visible(el))return;
              var text=(el.innerText||el.value||el.textContent||'').replace(/\\s+/g,'');
              if(text.indexOf(targets[t])>=0&&text.length<bestLength){
                best=el;bestLength=text.length;
              }
            });
            if(best){
              best.scrollIntoView({block:'center'});
              best.style.outline='3px solid #ff3b30';
              best.click();
              return targets[t];
            }
          }
          return '';
        })()
        """
    }

    static func applyFiltersScript(city: String, typeLabels: [String], searchMode: String,
                                   keyword: String, preFeeRange: String, lowConsumRange: String) -> String {
        let labels = typeLabels.map { jsLiteral($0) }.joined(separator: ",")
        return """
        (function(){
          var city=\(jsLiteral(city));
          var typeLabels=[\(labels)];
          var searchMode=\(jsLiteral(searchMode));
          var keyword=\(jsLiteral(keyword));
          var preFee=\(jsLiteral(preFeeRange));
          var lowConsum=\(jsLiteral(lowConsumRange));
          function clickText(selector,text){
            var items=Array.prototype.slice.call(document.querySelectorAll(selector));
            for(var i=0;i<items.length;i++){
              var t=(items[i].innerText||items[i].textContent||'').replace(/\\s+/g,'');
              if(t===text||t.indexOf(text)>=0){items[i].click();return true;}
            }
            return false;
          }
          var district=document.querySelector('.changeDistrict');
          if(district){district.click();}
          setTimeout(function(){
            clickText('#Address_div li',city);
            var confirm=document.querySelector('#cityRegion');
            if(confirm){confirm.click();}
          },500);
          setTimeout(function(){
            for(var i=0;i<typeLabels.length;i++){
              if(clickText('#type-info li',typeLabels[i])||clickText('#cardType-info li',typeLabels[i])){break;}
            }
          },1100);
          setTimeout(function(){
            if(preFee!=='全部'||lowConsum!=='全部'){
              var prestore=document.querySelector('.prestore');
              if(prestore){prestore.click();}
              setTimeout(function(){
                if(preFee!=='全部'){clickText('#choosePopup li',preFee);}
                if(lowConsum!=='全部'){clickText('#choosePopup li',lowConsum);}
                var feeBtn=document.querySelector('#businessFee');
                if(feeBtn){feeBtn.click();}
              },500);
            }
          },1600);
          setTimeout(function(){
            var modeBtn=document.querySelector(searchMode==='模糊'?'.mhsearch':'.jqsearch');
            if(modeBtn){modeBtn.click();}
            var inputs=document.querySelectorAll('#searchInput');
            inputs.forEach(function(input){
              input.value=keyword;
              input.dispatchEvent(new Event('input',{bubbles:true}));
              input.dispatchEvent(new Event('change',{bubbles:true}));
            });
            var searchBtn=document.querySelector('.search-btn');
            if(searchBtn){searchBtn.click();}
          },2300);
          return '正在把筛选应用到抓包页面（地区 '+city+'），约 3 秒后确认页面结果再开始扫号。';
        })()
        """
    }

    static func locateScript(number: String, clickBuy: Bool) -> String {
        let formatted = NumberAnalyzer.formatted(number)
        return """
        (function(){
          var number=\(jsLiteral(number));
          var formatted=\(jsLiteral(formatted));
          var dashed=number.slice(0,3)+'-'+number.slice(3,7)+'-'+number.slice(7);
          function visible(el){
            var r=el.getBoundingClientRect();
            var s=window.getComputedStyle(el);
            return r.width>0&&r.height>0&&s.display!=='none'&&s.visibility!=='hidden';
          }
          function containsNumber(el){
            var text=(el.innerText||el.textContent||'').replace(/\\s+/g,' ');
            return text.indexOf(number)>=0||text.indexOf(formatted)>=0||text.indexOf(dashed)>=0;
          }
          var cards=Array.prototype.slice.call(document.querySelectorAll('#num_div .qry-numdiv'));
          for(var c=0;c<cards.length;c++){
            var cardText=(cards[c].innerText||'').replace(/\\s+/g,' ');
            if(cardText.indexOf(number)>=0||cardText.indexOf(formatted)>=0){
              cards[c].scrollIntoView({block:'center'});
              cards[c].style.outline='4px solid #ff3b30';
              if(\(clickBuy ? "true" : "false")){cards[c].click();return 'clicked';}
              return 'located';
            }
          }
          var all=Array.prototype.slice.call(document.querySelectorAll('a,button,li,span,div,td,p'));
          var matches=all.filter(function(el){return visible(el)&&containsNumber(el);});
          if(!matches.length)return 'notfound';
          matches.sort(function(a,b){
            return (a.innerText||'').length-(b.innerText||'').length;
          });
          var target=matches[0];
          target.scrollIntoView({block:'center'});
          target.style.outline='4px solid #ff3b30';
          target.style.backgroundColor='rgba(255,59,48,0.12)';
          if(!\(clickBuy ? "true" : "false"))return 'located';
          var buyWords=['立即购买','立即办理','购买','预约','选号','办理','下单'];
          var node=target;
          for(var depth=0;depth<7&&node;depth++){
            var buttons=Array.prototype.slice.call(node.querySelectorAll('a,button,input'));
            for(var i=0;i<buttons.length;i++){
              var btn=buttons[i];
              if(!visible(btn))continue;
              var text=(btn.innerText||btn.value||btn.textContent||'').replace(/\\s+/g,'');
              for(var w=0;w<buyWords.length;w++){
                if(text.indexOf(buyWords[w])>=0){
                  btn.scrollIntoView({block:'center'});
                  btn.style.outline='4px solid #34c759';
                  btn.click();
                  return 'clicked';
                }
              }
            }
            node=node.parentElement;
          }
          return 'located';
        })()
        """
    }
}

// MARK: - 界面

struct WebViewRepresentable: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var store = ScanStore()

    var body: some View {
        TabView(selection: $store.selectedTab) {
            ScanTabView(store: store)
                .tabItem { Label("扫号", systemImage: "dot.radiowaves.left.and.right") }
                .tag(0)
            WebTabView(store: store)
                .tabItem { Label("官方网页", systemImage: "globe") }
                .tag(1)
            FavoritesTabView(store: store)
                .tabItem { Label("收藏", systemImage: "star.fill") }
                .tag(2)
            HelpTabView(store: store)
                .tabItem { Label("说明", systemImage: "questionmark.circle") }
                .tag(3)
        }
        .alert("去官方页下单？",
               isPresented: Binding(get: { store.pendingOrderNumber != nil },
                                    set: { if !$0 { store.pendingOrderNumber = nil } })) {
            Button("取消", role: .cancel) { store.pendingOrderNumber = nil }
            Button("定位购买入口") { store.confirmOrder() }
        } message: {
            if let number = store.pendingOrderNumber {
                Text("号码 \(NumberAnalyzer.formatted(number))，地区 \(store.province.name)·\(store.effectiveCity)。将跳转官方网页并尝试点击购买入口；套餐、验证码、实名、配送和支付请在官方页确认完成。靓号注意最低消费、预存和合约期。")
            }
        }
        .sheet(isPresented: $store.showImport) {
            ImportSheetView(store: store)
        }
    }
}

struct NumberRowView: View {
    @ObservedObject var store: ScanStore
    let number: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(NumberAnalyzer.formatted(number))
                    .font(.system(.title3, design: .monospaced).bold())
                Spacer()
                Text("\(NumberAnalyzer.score(for: number))分")
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.18))
                    .clipShape(Capsule())
            }
            Text(NumberAnalyzer.tags(for: number).joined(separator: " · "))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let info = store.numberInfo[number], !info.isEmpty {
                Text(info)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            HStack(spacing: 10) {
                Button {
                    store.toggleFavorite(number)
                } label: {
                    Label(store.favorites.contains(number) ? "已收藏" : "收藏",
                          systemImage: store.favorites.contains(number) ? "star.fill" : "star")
                }
                .buttonStyle(.bordered)
                Button("复制") { store.copyNumber(number) }
                    .buttonStyle(.bordered)
                Button("定位") {
                    store.selectedTab = 1
                    store.locateNumber(number, clickBuy: false)
                }
                .buttonStyle(.bordered)
                Button("去下单") { store.requestOrder(number) }
                    .buttonStyle(.borderedProminent)
            }
            .font(.caption)
        }
        .padding(.vertical, 4)
    }
}

struct ScanTabView: View {
    @ObservedObject var store: ScanStore

    var body: some View {
        NavigationStack {
            List {
                Section("扫号控制") {
                    HStack(spacing: 12) {
                        Button {
                            if store.isScanning {
                                store.stopScanning(reason: "已停止扫号。")
                            } else {
                                store.startScanning()
                            }
                        } label: {
                            Label(store.isScanning ? "停止扫号" : "开始扫号",
                                  systemImage: store.isScanning ? "stop.circle.fill" : "play.circle.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(store.isScanning ? .red : .green)

                        Button {
                            store.scanOnce()
                        } label: {
                            Label("扫一次", systemImage: "magnifyingglass")
                        }
                        .buttonStyle(.bordered)
                    }

                    Picker("扫号间隔", selection: $store.scanInterval) {
                        Text("0.10 秒（最快）").tag(0.1)
                        Text("0.20 秒").tag(0.2)
                        Text("0.30 秒").tag(0.3)
                        Text("0.50 秒").tag(0.5)
                        Text("1 秒").tag(1.0)
                        Text("1.5 秒").tag(1.5)
                        Text("2 秒").tag(2.0)
                        Text("3 秒").tag(3.0)
                        Text("5 秒").tag(5.0)
                        Text("10 秒").tag(10.0)
                    }
                    Toggle("扫号后自动换一批", isOn: $store.autoChangeBatch)
                    Toggle("每轮整页刷新", isOn: $store.autoReloadPage)
                    Toggle("命中后自动停止", isOn: $store.stopOnHit)
                    Toggle("命中后定位号码", isOn: $store.autoLocateOnHit)
                    Toggle("命中自动收藏", isOn: $store.autoFavoriteOnHit)
                    Toggle("命中通知提醒", isOn: $store.notifyOnHit)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(store.status)
                            .font(.footnote)
                        Text("已扫 \(store.scanCount) 次 · 累计号码 \(store.results.count) 个 · 命中 \(store.matchedResults.count) 个" +
                             (store.lastScanDate.map { " · 上次 " + timeText($0) } ?? ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("抓包页面对接（湖北靓号专区）") {
                    Button {
                        store.openCapturedPage()
                    } label: {
                        Label("打开抓包靓号页", systemImage: "doc.text.magnifyingglass")
                    }
                    Picker("搜索模式", selection: $store.searchMode) {
                        Text("精确").tag("精确")
                        Text("模糊").tag("模糊")
                    }
                    Picker("预存话费", selection: $store.preFeeRange) {
                        ForEach(["全部", "0元", "1-100元", "101-300元", "301-1000元"], id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    Picker("保底消费", selection: $store.lowConsumRange) {
                        ForEach(["全部", "0元", "1-100元", "101-300元", "301-1000元"], id: \.self) { item in
                            Text(item).tag(item)
                        }
                    }
                    Button {
                        store.applyFiltersToCapturedPage()
                    } label: {
                        Label("应用地区/类型/搜索到页面", systemImage: "slider.horizontal.3")
                    }
                    Text("抓包接口为加密请求，由官方页面处理加密与登录；App 自动操作页面筛选、重新搜索扫号并提取号码与预存信息。先在页面内登录，再应用筛选并开始扫号。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("选择地区") {
                    Picker("省份", selection: $store.provinceCode) {
                        ForEach(allProvinces) { province in
                            Text(province.name).tag(province.code)
                        }
                    }
                    .onChange(of: store.provinceCode) { _, _ in
                        if !store.province.cities.contains(store.city) {
                            store.city = store.province.cities.first ?? ""
                        }
                    }
                    Picker("城市", selection: $store.city) {
                        ForEach(store.province.cities, id: \.self) { city in
                            Text(city).tag(city)
                        }
                    }
                    TextField("自定义城市（可选，填了优先）", text: $store.customCity)
                    Toggle("全省归属扫号（轮扫各地市）", isOn: $store.provinceWide)
                    if store.provinceWide {
                        Text("将轮流切换\(store.province.name)各地市扫号，当前：\(store.scanCity)。切换地市需要时间，全省模式间隔最快 2 秒。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        store.openOfficialHome()
                    } label: {
                        Label("打开\(store.province.name)移动官方站", systemImage: "safari")
                    }
                    HStack {
                        Button("进入选号入口") { store.openNumberEntry() }
                            .buttonStyle(.bordered)
                        Button("定位地区") { store.locateCity() }
                            .buttonStyle(.bordered)
                    }
                }

                Section("号码类型") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], spacing: 8) {
                        ForEach(NumberType.allCases) { type in
                            Button(type.rawValue) {
                                store.numberTypeRaw = type.rawValue
                            }
                            .buttonStyle(.bordered)
                            .tint(store.numberTypeRaw == type.rawValue ? .blue : .gray)
                            .font(.caption)
                        }
                    }
                    Picker("号段", selection: $store.prefix) {
                        ForEach(mobilePrefixes, id: \.self) { prefix in
                            Text(prefix).tag(prefix)
                        }
                    }
                    TextField("包含数字/尾号（如 6688）", text: $store.keyword)
                        .keyboardType(.numberPad)
                    TextField("必须包含的数字（如 68）", text: $store.includeDigits)
                        .keyboardType(.numberPad)
                    TextField("排除的数字（如 4）", text: $store.excludeDigits)
                        .keyboardType(.numberPad)
                    Toggle("不含 4", isOn: $store.exclude4)
                    HStack {
                        Text("最低评分 \(Int(store.minScore))")
                        Slider(value: $store.minScore, in: 0...100, step: 5)
                    }
                    Toggle("删除分数低的号码（低于最低评分）", isOn: $store.removeLowScore)
                    Button(role: .destructive) {
                        store.removeLowScoreNumbers()
                    } label: {
                        Label("立即删除低分号码（\(store.lowScoreCount) 个）", systemImage: "trash")
                    }
                    Text("开启后，扫号和导入时低于最低评分的号码会自动删除；已收藏的号码保留。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("提示：类型选“全部号码”且不设其他条件时，扫到任意号码都会算命中。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("命中号码（\(store.matchedResults.count)）") {
                    if store.matchedResults.isEmpty {
                        Text("暂无命中。打开官方选号页后点“开始扫号”，默认每 1 秒扫一次，最快可调到 0.10 秒。")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(store.matchedResults, id: \.self) { number in
                            NumberRowView(store: store, number: number)
                        }
                    }
                }

                Section("全部扫到号码（\(store.results.count)）") {
                    HStack {
                        Button("导入号码") { store.showImport = true }
                            .buttonStyle(.bordered)
                        Button("清空结果", role: .destructive) { store.clearResults() }
                            .buttonStyle(.bordered)
                    }
                    ForEach(store.results.prefix(100), id: \.self) { number in
                        NumberRowView(store: store, number: number)
                    }
                }
            }
            .navigationTitle("中国移动扫号")
        }
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: date)
    }
}

struct WebTabView: View {
    @ObservedObject var store: ScanStore

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Button { store.webView.goBack() } label: { Image(systemName: "chevron.left") }
                        .disabled(!store.canGoBack)
                    Button { store.webView.goForward() } label: { Image(systemName: "chevron.right") }
                        .disabled(!store.canGoForward)
                    TextField("官方网址", text: $store.address)
                        .textFieldStyle(.roundedBorder)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .onSubmit { store.load(store.address) }
                    Button { store.reloadPage() } label: { Image(systemName: "arrow.clockwise") }
                }
                .padding(8)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        Button(store.isScanning ? "停止扫号" : "开始扫号（\(store.formatInterval(store.scanInterval))）") {
                            if store.isScanning {
                                store.stopScanning(reason: "已停止扫号。")
                            } else {
                                store.startScanning()
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(store.isScanning ? .red : .green)
                        Button("扫一次") { store.scanOnce() }
                            .buttonStyle(.bordered)
                        Button("选号入口") { store.openNumberEntry() }
                            .buttonStyle(.bordered)
                        Button("定位地区") { store.locateCity() }
                            .buttonStyle(.bordered)
                        Button("抓包靓号页") { store.openCapturedPage() }
                            .buttonStyle(.bordered)
                        Button("应用筛选") { store.applyFiltersToCapturedPage() }
                            .buttonStyle(.bordered)
                        Button("官方首页") { store.openOfficialHome() }
                            .buttonStyle(.bordered)
                        Button(store.desktopMode ? "手机版" : "电脑版") {
                            store.desktopMode.toggle()
                            store.applyUserAgent()
                            store.reloadPage()
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }

                WebViewRepresentable(webView: store.webView)

                Text(store.status)
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color.secondary.opacity(0.08))
            }
            .navigationTitle(store.pageTitle.isEmpty ? "官方网页" : store.pageTitle)
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

struct FavoritesTabView: View {
    @ObservedObject var store: ScanStore

    var body: some View {
        NavigationStack {
            List {
                if store.favorites.isEmpty {
                    Text("暂无收藏。扫号命中后会自动收藏，也可在结果里点“收藏”。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(store.favorites, id: \.self) { number in
                        NumberRowView(store: store, number: number)
                    }
                    .onDelete { offsets in
                        let numbers = offsets.map { store.favorites[$0] }
                        for number in numbers {
                            store.toggleFavorite(number)
                        }
                    }
                }
            }
            .navigationTitle("收藏号码")
        }
    }
}

struct HelpTabView: View {
    @ObservedObject var store: ScanStore

    var body: some View {
        NavigationStack {
            List {
                Section("扫号用法") {
                    Text("1. 在“扫号”页选择省份、城市和号码类型。")
                    Text("2. 点“打开抓包靓号页”进入湖北靓号专区，在页面内登录后点“应用地区/类型/搜索到页面”；其他省份可打开对应官方站进入选号页。登录状态会保留。")
                    Text("3. 点“开始扫号”，默认每 1 秒扫描一次当前官方页号码（间隔可调，最快 0.10 秒）；开启“扫号后自动换一批”时，每轮会尝试点击官方页的换一批/刷新号码。")
                    Text("4. 命中后自动收藏、提醒并高亮定位号码。点“去下单”后，在官方页选套餐、填入网/配送信息、提交订单并支付。")
                }
                Section("自助下单提醒") {
                    Text("本 App 不是中国移动官方应用，只打开 10086.cn 官方网站辅助扫号和定位下单入口。")
                    Text("验证码、实名认证、协议确认和支付必须由你本人在官方页完成；App 不绕过验证码，也不自动提交订单或支付。")
                    Text("靓号通常有最低消费、预存话费和合约期，下单前请看清官方页规则。号码是否可下单以官方页实时结果为准。")
                    Text("扫号太频繁可能触发官方风控或验证码；如页面异常，请停止扫号、手动刷新，或把间隔调大。")
                }
                Section("数据与登录") {
                    Text("收藏、扫号结果和筛选条件保存在本机。官方站 Cookie 保存在本机网页数据中，不保存身份证和支付信息。")
                    Button("清除官方站登录状态", role: .destructive) {
                        store.clearWebsiteData()
                    }
                }
                Section("版本") {
                    Text("中国移动扫号 1.2 · 全省轮扫与低分删除 · 扫号间隔默认 1 秒，最快 0.10 秒")
                }
            }
            .navigationTitle("使用说明")
        }
    }
}

struct ImportSheetView: View {
    @ObservedObject var store: ScanStore
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("粘贴一批号码，App 会识别 11 位手机号并按当前条件筛选。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                TextEditor(text: $text)
                    .frame(minHeight: 220)
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.secondary.opacity(0.3)))
                Button("导入并筛选") {
                    store.importNumbers(from: text)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                Spacer()
            }
            .padding()
            .navigationTitle("导入号码")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}
