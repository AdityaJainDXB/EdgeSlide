// Checks old saved rules (no appID/appName) still decode. Run: scripts/check-rule-compat.sh
import Foundation
let old = #"[{"id":"6F1B7E8A-0000-4000-8000-000000000001","enabled":true,"spot":"right","gesture":"slide","mods":["control"],"action":{"kind":"volume","text":"","keyCode":0,"keyMods":[],"label":""}}]"#
let rules = try! JSONDecoder().decode([Rule].self, from: Data(old.utf8))
precondition(rules.count == 1 && rules[0].appID == nil && rules[0].appName == nil && rules[0].spot == .right)
var scoped = rules[0]; scoped.appID = "com.apple.Safari"; scoped.appName = "Safari"
let back = try! JSONDecoder().decode([Rule].self, from: JSONEncoder().encode([scoped]))
precondition(back[0].appID == "com.apple.Safari" && back[0].appName == "Safari")
print("OK: old JSON decodes; scoped rule round-trips")
