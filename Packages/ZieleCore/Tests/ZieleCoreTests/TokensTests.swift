import Foundation
import Testing
@testable import ZieleCore

private func tokensJSON() throws -> [String: Any] {
    let data = try Data(contentsOf: repoRoot.appending(path: "design/tokens.json"))
    return try JSONSerialization.jsonObject(with: data) as! [String: Any]
}

private func dictionary(_ c: ColorTokens) -> [String: String] {
    ["bg": c.bg, "text": c.text, "textSecondary": c.textSecondary, "textMuted": c.textMuted,
     "placeholder": c.placeholder, "surface": c.surface, "border": c.border,
     "borderStrong": c.borderStrong, "chipBorder": c.chipBorder, "track": c.track,
     "fill": c.fill, "onFill": c.onFill]
}

@Test func colorTokensMatchJSON() throws {
    let color = try tokensJSON()["color"] as! [String: [String: String]]
    #expect(dictionary(Tokens.light) == color["light"])
    #expect(dictionary(Tokens.dark) == color["dark"])
}

@Test func typeSpaceRadiusSizeMatchJSON() throws {
    let json = try tokensJSON()
    let type = json["type"] as! [String: [String: Any]]
    #expect(Set(type.keys) == Set(Tokens.type.keys))
    for (name, spec) in type {
        let token = try #require(Tokens.type[name])
        #expect(token.size == (spec["size"] as! NSNumber).doubleValue, "\(name).size")
        #expect(token.weight == (spec["weight"] as! NSNumber).intValue, "\(name).weight")
        #expect(token.letterSpacing == ((spec["letterSpacing"] as? NSNumber)?.doubleValue ?? 0), "\(name).letterSpacing")
        #expect(token.lineHeight == (spec["lineHeight"] as? NSNumber)?.doubleValue, "\(name).lineHeight")
        #expect(token.mono == (spec["font"] as! String == "mono"), "\(name).font")
        #expect(token.uppercase == (spec["transform"] as? String == "uppercase"), "\(name).transform")
    }
    for key in ["space", "radius", "size"] {
        let expected = (json[key] as! [String: NSNumber]).mapValues(\.doubleValue)
        let actual = key == "space" ? Tokens.space : key == "radius" ? Tokens.radius : Tokens.size
        #expect(actual == expected, "\(key)")
    }
}

@Test(arguments: [Tokens.light, Tokens.dark])
func textContrastAtLeast4_5(_ c: ColorTokens) {
    for fg in [c.text, c.textSecondary, c.textMuted] {
        #expect(contrast(fg, c.bg) >= 4.5)
        #expect(contrast(fg, c.surface) >= 4.5)
    }
    #expect(contrast(c.placeholder, c.bg) >= 4.5)
    #expect(contrast(c.onFill, c.fill) >= 4.5)
}
