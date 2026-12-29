//
//  Item.swift
//  SGLandTransport
//
//  Created by Sascha Derungs on 26/12/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date = Date()
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
