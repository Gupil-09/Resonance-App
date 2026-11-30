//
//  NotificationNames.swift
//  Resonance
//
//  Created by Ramanjot Singh on 18/12/25.
//

import Foundation

extension Notification.Name {
    static let firstBookCreated = Notification.Name("firstBookCreated")
    static let shouldShowDashboard = Notification.Name("shouldShowDashboard")
    static let bookStatusChanged = Notification.Name("bookStatusChanged")
    static let bookProgressUpdated = Notification.Name("bookProgressUpdated")
    static let listenerCatalogChanged = Notification.Name("listenerCatalogChanged")
    static let moderationBlocksChanged = Notification.Name("moderationBlocksChanged")
    static let authorVerificationStatusChanged = Notification.Name("authorVerificationStatusChanged")
    static let adminQueueFocusPending = Notification.Name("adminQueueFocusPending")
    static let adminVerificationDecisionMade = Notification.Name("adminVerificationDecisionMade")
}
