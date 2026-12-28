import Foundation
import LanternKit

// `--apple` also reads the run counts of all of Apple's services, and says how long that took.
print(
    Mac.real.servicesReport(
        clock: .system, withRunsOfApples: CommandLine.arguments.contains("--apple")))
