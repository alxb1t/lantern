import Foundation
import Security

/// The signature of a program, through the system's code-signing interface. It only reads. Which file it is, the
/// service chooses: the interface is handed a plain file or a folder, which is how a bundle is signed, and nothing else,
/// for the opening of a named pipe waits until somebody writes into it.
///
/// A reading has no limit of time of its own. What was tried answers: a bundle whose `Info.plist` is a named pipe, on
/// GitHub's Mac (`LiveSignature`). Not shown, and not guarded against: a pipe in another place of a bundle, a program
/// that is swapped for a pipe between the look at its kind and the call, and one on a volume that no longer answers.
public struct SecuritySignatureReader: SignatureReader {
    public init() {}

    public func read(_ path: String) -> Reading<Signature> {
        let how = "SecCodeCopySigningInformation"
        var status = stat()
        guard stat(path, &status) == 0 else {
            // A file that is not there has no signature, which is not as one that could not be read.
            return Reading(errno == ENOENT ? Signature(team: nil, isThere: false) : nil, how: how)
        }
        let kind = status.st_mode & S_IFMT
        return Reading(kind == S_IFREG || kind == S_IFDIR ? signature(of: path) : nil, how: how)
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
