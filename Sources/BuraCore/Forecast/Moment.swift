// SPDX-License-Identifier: GPL-3.0-only
import Foundation

public class Moment {
    public let timeZdt: Date
    public let zone: TimeZone

    public var timeInstant: Date { timeZdt }

    public init(timeZdt: Date, zone: TimeZone) {
        self.timeZdt = timeZdt
        self.zone = zone
    }
}
