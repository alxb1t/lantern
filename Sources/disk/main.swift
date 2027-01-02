import Foundation
import LanternKit
import LanternTools

// `make disk` runs this twice. With a file it scans, and writes there what is to be set against `du`. With `--against`,
// that file and what `du -sk` has said since, it sets the two against each other, and ends with 1 above 5%.
let check = DiskCheck(.real)
let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.count == 3, arguments[0] == "--against" {
    let compared = check.compare(
        scanned: try String(contentsOfFile: arguments[1], encoding: .utf8),
        du: try String(contentsOfFile: arguments[2], encoding: .utf8))
    print(compared.report)
    exit(compared.isWithin ? 0 : 1)
}
guard arguments.count == 1 else { fatalError("disk <file for the sizes>: run it as make disk") }
let scanned = check.scan()
print(scanned.report)
try scanned.toCompare.write(toFile: arguments[0], atomically: true, encoding: .utf8)
