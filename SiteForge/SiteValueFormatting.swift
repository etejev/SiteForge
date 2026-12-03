import Foundation

// OD-091 (owner 2026-12-01 3:47 PM, ADR-0167): authored-site date and number
// formatting per language. SiteForge ships its own small, versioned table
// instead of calling Foundation/ICU formatters at export time, so the same
// project writes the same bytes on every Mac and macOS version. Gregorian
// calendar and Western digits 0–9 in every language (v1). Data transcribed
// from CLDR 44 (gregorian format-wide/abbreviated months, date formats,
// latn number symbols); SiteForge's short style always writes the full year.
// A language without an entry uses English and Check Website says so.

/// One language's formats. `english` reproduces the strings SiteForge wrote
/// before OD-091 exactly, so sites without languages (or English only) are
/// byte-identical.
struct SiteValueFormats: Equatable, Sendable {
    /// Bumped whenever table data changes (affected languages' output changes).
    static let tableVersion = 1

    /// Lowercased BCP 47 code of the table entry, e.g. `fr-ca`.
    let code: String
    let monthNames: [String]
    let monthAbbreviations: [String]
    /// Pattern tokens: `d` `dd` day, `M` `MM` month number, `MMM` abbreviated
    /// and `MMMM` full month name, `y` year; text in single quotes and every
    /// other character is literal.
    let shortPattern: String
    let mediumPattern: String
    let longPattern: String
    let dayMonthYearPattern: String
    let decimalSeparator: String
    let groupingSeparator: String
    let primaryGrouping: Int
    let secondaryGrouping: Int
    /// Integers shorter than `primaryGrouping + minimumGroupingDigits` digits
    /// are not grouped (CLDR minimumGroupingDigits, e.g. 2 for Spanish).
    let minimumGroupingDigits: Int

    init(code: String, months: [String], abbreviations: [String], short: String, medium: String, long: String,
         dayMonthYear: String? = nil, decimal: String, grouping: String, primaryGrouping: Int = 3,
         secondaryGrouping: Int? = nil, minimumGroupingDigits: Int = 1) {
        self.code = code
        monthNames = months
        monthAbbreviations = abbreviations
        shortPattern = short
        mediumPattern = medium
        longPattern = long
        dayMonthYearPattern = dayMonthYear ?? long
        decimalSeparator = decimal
        groupingSeparator = grouping
        self.primaryGrouping = primaryGrouping
        self.secondaryGrouping = secondaryGrouping ?? primaryGrouping
        self.minimumGroupingDigits = minimumGroupingDigits
    }

    // MARK: Dates

    /// `formatDate(date, style)`: `iso` and `year` never change with the language.
    func format(_ date: SiteExpressionDate, style: String) -> String {
        switch style {
        case "short": return render(shortPattern, date)
        case "medium": return render(mediumPattern, date)
        case "long": return render(longPattern, date)
        case "dayMonthYear": return render(dayMonthYearPattern, date)
        case "year": return String(date.year)
        default: return date.iso
        }
    }

    func render(_ pattern: String, _ date: SiteExpressionDate) -> String {
        let characters = Array(pattern)
        var result = ""
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character == "'" {
                var end = index + 1
                while end < characters.count, characters[end] != "'" { end += 1 }
                if end == index + 1 {
                    result.append("'")
                } else {
                    result += String(characters[(index + 1)..<end])
                }
                index = Swift.min(end + 1, characters.count)
                continue
            }
            guard character == "d" || character == "M" || character == "y" else {
                result.append(character)
                index += 1
                continue
            }
            var run = 1
            while index + run < characters.count, characters[index + run] == character { run += 1 }
            result += field(character, count: run, date)
            index += run
        }
        return result
    }

    private func field(_ letter: Character, count: Int, _ date: SiteExpressionDate) -> String {
        switch letter {
        case "d":
            return count >= 2 ? Self.padded(date.day) : String(date.day)
        case "M":
            switch count {
            case 1: return String(date.month)
            case 2: return Self.padded(date.month)
            case 3: return monthAbbreviations[date.month - 1]
            default: return monthNames[date.month - 1]
            }
        default:
            return String(date.year)
        }
    }

    private static func padded(_ value: Int) -> String { value < 10 ? "0" + String(value) : String(value) }

    // MARK: Numbers

    /// `format(number, decimals)`: rounded as before (POSIX `%.Nf`), with this
    /// language's decimal mark and no grouping (English output unchanged).
    func decimalText(_ value: Double, decimals: Int) -> String {
        let text = String(format: "%.\(decimals)f", value)
        return decimalSeparator == "." ? text : text.replacingOccurrences(of: ".", with: decimalSeparator)
    }

    /// `formatNumber(number, decimals)`: rounded like `format`, grouped and
    /// with this language's separators; ASCII minus sign. Empty for a value
    /// that is not finite.
    func groupedText(_ value: Double, decimals: Int) -> String {
        guard value.isFinite else { return "" }
        let text = String(format: "%.\(decimals)f", value)
        var integer = Substring(text)
        var fraction = Substring("")
        if let dot = text.firstIndex(of: ".") {
            integer = text[..<dot]
            fraction = text[text.index(after: dot)...]
        }
        var sign = ""
        if integer.hasPrefix("-") {
            sign = "-"
            integer = integer.dropFirst()
        }
        let grouped = group(String(integer))
        return sign + grouped + (fraction.isEmpty ? "" : decimalSeparator + String(fraction))
    }

    func group(_ digits: String) -> String {
        let characters = Array(digits)
        guard primaryGrouping > 0, secondaryGrouping > 0,
              characters.count >= primaryGrouping + minimumGroupingDigits else { return digits }
        var groups: [String] = []
        var end = characters.count
        var size = primaryGrouping
        while end > 0 {
            let start = Swift.max(0, end - size)
            groups.insert(String(characters[start..<end]), at: 0)
            end = start
            size = secondaryGrouping
        }
        return groups.joined(separator: groupingSeparator)
    }

    // MARK: Lookup

    /// The formats for a site language's code: the exact entry, then
    /// language + script (or a known region alias), then the language alone;
    /// otherwise English with `isBuiltIn == false` (Check Website notes it).
    static func forLanguage(_ code: String) -> (formats: SiteValueFormats, isBuiltIn: Bool) {
        let wanted = code.lowercased()
        if let found = entry(wanted) { return (found, true) }
        let parts = wanted.split(separator: "-").map(String.init)
        if parts.count > 2, let found = entry(parts[0] + "-" + parts[1]) { return (found, true) }
        if let first = parts.first, let found = entry(first) { return (found, true) }
        return (english, false)
    }

    private static func entry(_ code: String) -> SiteValueFormats? {
        byCode[aliases[code] ?? code]
    }

    /// Region and legacy codes that map to another entry than their language.
    static let aliases: [String: String] = [
        "en-us": "en", "pt-pt": "pt", "zh": "zh-hans", "zh-cn": "zh-hans", "zh-sg": "zh-hans",
        "zh-tw": "zh-hant", "zh-hk": "zh-hant", "zh-mo": "zh-hant", "no": "nb", "iw": "he", "in": "id",
    ]

    /// The Languages sheet sample, e.g. "1 December 2026 · 1,234.50".
    static func sample(forLanguage code: String) -> (text: String, isBuiltIn: Bool) {
        let found = forLanguage(code)
        guard let date = SiteExpressionDate(year: 2026, month: 12, day: 1) else { return ("", found.isBuiltIn) }
        return (found.formats.format(date, style: "dayMonthYear") + " · " + found.formats.groupedText(1234.5, decimals: 2),
                found.isBuiltIn)
    }

    static let unsupportedNote = "English formats (no built-in formats for this language)"
    /// Check Website finding code (information, not a warning).
    static let unsupportedFindingCode = "formatting-unsupported-language"

    // MARK: Table (~30 seed languages, OD-091 D4)

    static let english = SiteValueFormats(code: "en",
        months: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
        abbreviations: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"],
        short: "M/d/y", medium: "MMM d, y", long: "MMMM d, y", dayMonthYear: "d MMMM y", decimal: ".", grouping: ",")

    private static let englishMonths: [String] = english.monthNames
    private static let englishAbbreviations: [String] = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sept", "Oct", "Nov", "Dec"]

    static let britishEnglish = SiteValueFormats(code: "en-gb", months: englishMonths, abbreviations: englishAbbreviations,
        short: "dd/MM/y", medium: "d MMM y", long: "d MMMM y", decimal: ".", grouping: ",")
    static let australianEnglish = SiteValueFormats(code: "en-au", months: englishMonths, abbreviations: englishAbbreviations,
        short: "d/M/y", medium: "d MMM y", long: "d MMMM y", decimal: ".", grouping: ",")
    static let canadianEnglish = SiteValueFormats(code: "en-ca", months: englishMonths, abbreviations: englishAbbreviations,
        short: "y-MM-dd", medium: "MMM d, y", long: "MMMM d, y", dayMonthYear: "d MMMM y", decimal: ".", grouping: ",")

    private static let frenchMonths: [String] = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
                                                 "septembre", "octobre", "novembre", "décembre"]
    static let french = SiteValueFormats(code: "fr", months: frenchMonths,
        abbreviations: ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."],
        short: "dd/MM/y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: "\u{202F}")
    static let canadianFrench = SiteValueFormats(code: "fr-ca", months: frenchMonths,
        abbreviations: ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juill.", "août", "sept.", "oct.", "nov.", "déc."],
        short: "y-MM-dd", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: "\u{00A0}")

    static let german = SiteValueFormats(code: "de",
        months: ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"],
        abbreviations: ["Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sept.", "Okt.", "Nov.", "Dez."],
        short: "dd.MM.y", medium: "d. MMM y", long: "d. MMMM y", decimal: ",", grouping: ".")

    private static let spanishMonths: [String] = ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto",
                                                  "septiembre", "octubre", "noviembre", "diciembre"]
    static let spanish = SiteValueFormats(code: "es", months: spanishMonths,
        abbreviations: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sept", "oct", "nov", "dic"],
        short: "d/M/y", medium: "d MMM y", long: "d 'de' MMMM 'de' y", decimal: ",", grouping: ".", minimumGroupingDigits: 2)
    static let mexicanSpanish = SiteValueFormats(code: "es-mx", months: spanishMonths,
        abbreviations: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"],
        short: "dd/MM/y", medium: "d MMM y", long: "d 'de' MMMM 'de' y", decimal: ".", grouping: ",")

    static let italian = SiteValueFormats(code: "it",
        months: ["gennaio", "febbraio", "marzo", "aprile", "maggio", "giugno", "luglio", "agosto", "settembre", "ottobre",
                 "novembre", "dicembre"],
        abbreviations: ["gen", "feb", "mar", "apr", "mag", "giu", "lug", "ago", "set", "ott", "nov", "dic"],
        short: "dd/MM/y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: ".")

    private static let portugueseMonths: [String] = ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho",
                                                     "agosto", "setembro", "outubro", "novembro", "dezembro"]
    private static let portugueseAbbreviations: [String] = ["jan.", "fev.", "mar.", "abr.", "mai.", "jun.", "jul.", "ago.",
                                                            "set.", "out.", "nov.", "dez."]
    static let portuguese = SiteValueFormats(code: "pt", months: portugueseMonths, abbreviations: portugueseAbbreviations,
        short: "dd/MM/y", medium: "d 'de' MMM 'de' y", long: "d 'de' MMMM 'de' y", decimal: ",", grouping: "\u{00A0}",
        minimumGroupingDigits: 2)
    static let brazilianPortuguese = SiteValueFormats(code: "pt-br", months: portugueseMonths, abbreviations: portugueseAbbreviations,
        short: "dd/MM/y", medium: "d 'de' MMM 'de' y", long: "d 'de' MMMM 'de' y", decimal: ",", grouping: ".")

    static let dutch = SiteValueFormats(code: "nl",
        months: ["januari", "februari", "maart", "april", "mei", "juni", "juli", "augustus", "september", "oktober",
                 "november", "december"],
        abbreviations: ["jan", "feb", "mrt", "apr", "mei", "jun", "jul", "aug", "sep", "okt", "nov", "dec"],
        short: "dd-MM-y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: ".")

    static let swedish = SiteValueFormats(code: "sv",
        months: ["januari", "februari", "mars", "april", "maj", "juni", "juli", "augusti", "september", "oktober",
                 "november", "december"],
        abbreviations: ["jan.", "feb.", "mars", "apr.", "maj", "juni", "juli", "aug.", "sep.", "okt.", "nov.", "dec."],
        short: "y-MM-dd", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: "\u{00A0}")

    static let danish = SiteValueFormats(code: "da",
        months: ["januar", "februar", "marts", "april", "maj", "juni", "juli", "august", "september", "oktober",
                 "november", "december"],
        abbreviations: ["jan.", "feb.", "mar.", "apr.", "maj", "jun.", "jul.", "aug.", "sep.", "okt.", "nov.", "dec."],
        short: "dd.MM.y", medium: "d. MMM y", long: "d. MMMM y", decimal: ",", grouping: ".")

    static let norwegianBokmal = SiteValueFormats(code: "nb",
        months: ["januar", "februar", "mars", "april", "mai", "juni", "juli", "august", "september", "oktober",
                 "november", "desember"],
        abbreviations: ["jan.", "feb.", "mar.", "apr.", "mai", "jun.", "jul.", "aug.", "sep.", "okt.", "nov.", "des."],
        short: "dd.MM.y", medium: "d. MMM y", long: "d. MMMM y", decimal: ",", grouping: "\u{00A0}")

    static let finnish = SiteValueFormats(code: "fi",
        months: ["tammikuuta", "helmikuuta", "maaliskuuta", "huhtikuuta", "toukokuuta", "kesäkuuta", "heinäkuuta",
                 "elokuuta", "syyskuuta", "lokakuuta", "marraskuuta", "joulukuuta"],
        abbreviations: ["tammik.", "helmik.", "maalisk.", "huhtik.", "toukok.", "kesäk.", "heinäk.", "elok.", "syysk.",
                        "lokak.", "marrask.", "jouluk."],
        short: "d.M.y", medium: "d.M.y", long: "d. MMMM y", decimal: ",", grouping: "\u{00A0}")

    static let polish = SiteValueFormats(code: "pl",
        months: ["stycznia", "lutego", "marca", "kwietnia", "maja", "czerwca", "lipca", "sierpnia", "września",
                 "października", "listopada", "grudnia"],
        abbreviations: ["sty", "lut", "mar", "kwi", "maj", "cze", "lip", "sie", "wrz", "paź", "lis", "gru"],
        short: "dd.MM.y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: "\u{00A0}", minimumGroupingDigits: 2)

    static let czech = SiteValueFormats(code: "cs",
        months: ["ledna", "února", "března", "dubna", "května", "června", "července", "srpna", "září", "října",
                 "listopadu", "prosince"],
        abbreviations: ["led", "úno", "bře", "dub", "kvě", "čvn", "čvc", "srp", "zář", "říj", "lis", "pro"],
        short: "dd.MM.y", medium: "d. M. y", long: "d. MMMM y", decimal: ",", grouping: "\u{00A0}")

    static let turkish = SiteValueFormats(code: "tr",
        months: ["Ocak", "Şubat", "Mart", "Nisan", "Mayıs", "Haziran", "Temmuz", "Ağustos", "Eylül", "Ekim", "Kasım", "Aralık"],
        abbreviations: ["Oca", "Şub", "Mar", "Nis", "May", "Haz", "Tem", "Ağu", "Eyl", "Eki", "Kas", "Ara"],
        short: "dd.MM.y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: ".")

    static let russian = SiteValueFormats(code: "ru",
        months: ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября",
                 "ноября", "декабря"],
        abbreviations: ["янв.", "февр.", "мар.", "апр.", "мая", "июн.", "июл.", "авг.", "сент.", "окт.", "нояб.", "дек."],
        short: "dd.MM.y", medium: "d MMM y 'г.'", long: "d MMMM y 'г.'", decimal: ",", grouping: "\u{00A0}")

    static let ukrainian = SiteValueFormats(code: "uk",
        months: ["січня", "лютого", "березня", "квітня", "травня", "червня", "липня", "серпня", "вересня", "жовтня",
                 "листопада", "грудня"],
        abbreviations: ["січ.", "лют.", "бер.", "квіт.", "трав.", "черв.", "лип.", "серп.", "вер.", "жовт.", "лист.", "груд."],
        short: "dd.MM.y", medium: "d MMM y 'р.'", long: "d MMMM y 'р.'", decimal: ",", grouping: "\u{00A0}")

    static let greek = SiteValueFormats(code: "el",
        months: ["Ιανουαρίου", "Φεβρουαρίου", "Μαρτίου", "Απριλίου", "Μαΐου", "Ιουνίου", "Ιουλίου", "Αυγούστου",
                 "Σεπτεμβρίου", "Οκτωβρίου", "Νοεμβρίου", "Δεκεμβρίου"],
        abbreviations: ["Ιαν", "Φεβ", "Μαρ", "Απρ", "Μαΐ", "Ιουν", "Ιουλ", "Αυγ", "Σεπ", "Οκτ", "Νοε", "Δεκ"],
        short: "d/M/y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: ".")

    static let arabic = SiteValueFormats(code: "ar",
        months: ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
        abbreviations: ["يناير", "فبراير", "مارس", "أبريل", "مايو", "يونيو", "يوليو", "أغسطس", "سبتمبر", "أكتوبر", "نوفمبر", "ديسمبر"],
        short: "d/M/y", medium: "d MMM y", long: "d MMMM y", decimal: ".", grouping: ",")

    static let hebrew = SiteValueFormats(code: "he",
        months: ["ינואר", "פברואר", "מרץ", "אפריל", "מאי", "יוני", "יולי", "אוגוסט", "ספטמבר", "אוקטובר", "נובמבר", "דצמבר"],
        abbreviations: ["ינו׳", "פבר׳", "מרץ", "אפר׳", "מאי", "יוני", "יולי", "אוג׳", "ספט׳", "אוק׳", "נוב׳", "דצמ׳"],
        short: "d.M.y", medium: "d בMMM y", long: "d בMMMM y", decimal: ".", grouping: ",")

    private static let numberedMonthsJapanese: [String] = (1...12).map { String($0) + "月" }
    static let japanese = SiteValueFormats(code: "ja", months: numberedMonthsJapanese, abbreviations: numberedMonthsJapanese,
        short: "y/MM/dd", medium: "y/MM/dd", long: "y年M月d日", decimal: ".", grouping: ",")

    private static let numberedMonthsKorean: [String] = (1...12).map { String($0) + "월" }
    static let korean = SiteValueFormats(code: "ko", months: numberedMonthsKorean, abbreviations: numberedMonthsKorean,
        short: "y. M. d.", medium: "y. M. d.", long: "y년 M월 d일", decimal: ".", grouping: ",")

    private static let chineseMonths: [String] = ["一月", "二月", "三月", "四月", "五月", "六月", "七月", "八月", "九月", "十月",
                                                  "十一月", "十二月"]
    static let simplifiedChinese = SiteValueFormats(code: "zh-hans", months: chineseMonths, abbreviations: numberedMonthsJapanese,
        short: "y/M/d", medium: "y年M月d日", long: "y年M月d日", decimal: ".", grouping: ",")
    static let traditionalChinese = SiteValueFormats(code: "zh-hant", months: chineseMonths, abbreviations: numberedMonthsJapanese,
        short: "y/M/d", medium: "y年M月d日", long: "y年M月d日", decimal: ".", grouping: ",")

    static let hindi = SiteValueFormats(code: "hi",
        months: ["जनवरी", "फ़रवरी", "मार्च", "अप्रैल", "मई", "जून", "जुलाई", "अगस्त", "सितंबर", "अक्तूबर", "नवंबर", "दिसंबर"],
        abbreviations: ["जन॰", "फ़र॰", "मार्च", "अप्रैल", "मई", "जून", "जुल॰", "अग॰", "सित॰", "अक्तू॰", "नव॰", "दिस॰"],
        short: "d/M/y", medium: "d MMM y", long: "d MMMM y", decimal: ".", grouping: ",", primaryGrouping: 3, secondaryGrouping: 2)

    static let indonesian = SiteValueFormats(code: "id",
        months: ["Januari", "Februari", "Maret", "April", "Mei", "Juni", "Juli", "Agustus", "September", "Oktober",
                 "November", "Desember"],
        abbreviations: ["Jan", "Feb", "Mar", "Apr", "Mei", "Jun", "Jul", "Agu", "Sep", "Okt", "Nov", "Des"],
        short: "dd/MM/y", medium: "d MMM y", long: "d MMMM y", decimal: ",", grouping: ".")

    private static let vietnameseMonths: [String] = (1...12).map { "tháng " + String($0) }
    private static let vietnameseAbbreviations: [String] = (1...12).map { "thg " + String($0) }
    static let vietnamese = SiteValueFormats(code: "vi", months: vietnameseMonths, abbreviations: vietnameseAbbreviations,
        short: "dd/MM/y", medium: "d MMM, y", long: "d MMMM, y", decimal: ",", grouping: ".")

    /// Every built-in entry, one per code.
    static let table: [SiteValueFormats] = [
        english, britishEnglish, australianEnglish, canadianEnglish, french, canadianFrench, german, spanish, mexicanSpanish,
        italian, portuguese, brazilianPortuguese, dutch, swedish, danish, norwegianBokmal, finnish, polish, czech, turkish,
        russian, ukrainian, greek, arabic, hebrew, japanese, korean, simplifiedChinese, traditionalChinese, hindi,
        indonesian, vietnamese,
    ]

    private static let byCode: [String: SiteValueFormats] = Dictionary(table.map { ($0.code, $0) },
                                                                       uniquingKeysWith: { first, _ in first })
}
