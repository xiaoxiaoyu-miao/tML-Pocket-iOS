import Foundation

/// Looks up a localized string from the app bundle (`en.lproj` / `zh-Hans.lproj`) and
/// substitutes optional printf-style arguments. Falls back to `key` (English source text)
/// when no translation exists.
func tmlL(_ key: String, _ args: CVarArg...) -> String {
    let format = NSLocalizedString(key, comment: "")
    guard !args.isEmpty else { return format }
    return String(format: format, locale: Locale.current, arguments: args)
}
