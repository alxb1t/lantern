import Foundation
import Security

/// The signature of a program, through the system's code-signing interface. It only reads.
public struct SecuritySignatureReader: SignatureReader {
    public init() {}

    public func read(_ path: String) -> Reading<Signature> {
        // A file that is not there has no signature, which is not as one that could not be read.
        let isGone = access(path, F_OK) != 0 && errno == ENOENT
        return Reading(
            isGone ? Signature(team: nil, isThere: false) : signature(of: path),
            how: "SecCodeCopySigningInformation")
    }

    private func signature(of path: String) -> Signature? {
        var code: SecStaticCode?
        let file = URL(filePath: path) as CFURL
        guard SecStaticCodeCreateWithPath(file, [], &code) == errSecSuccess, let code else {
            return nil
        }
        var information: CFDictionary?
        let flags = SecCSFlags(rawValue: kSecCSSigningInformation)
        guard SecCodeCopySigningInformation(code, flags, &information) == errSecSuccess,
            let information = information as? [String: Any]
        else { return nil }
        return Signature(team: information[kSecCodeInfoTeamIdentifier as String] as? String)
    }
}
