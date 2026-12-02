//
//  User.swift
//  Userpilot SDK
//
//  Created by Userpilot on 15/09/2024.
//  Copyright © 2024 Userpilot. All rights reserved.
//

import Foundation
import UIKit

/// Pending identify data restored by the SDK. The backend owns the merged user profile.
internal struct User {
    var userId: String
    var properties: [String: Any]
    var company: [String: Any]

    init(userId: String = "", properties: [String: Any] = [:], company: [String: Any] = [:]) {
        self.userId = userId
        self.properties = properties
        self.company = company
    }
}

extension User: CustomStringConvertible {
    var description: String {
        let propertiesDescription = properties.map { "\($0): \($1)" }.joined(separator: ", ")
        let companyDescription = company.map { "\($0): \($1)" }.joined(separator: ", ")

        return """
        User:
        - userId: \(userId)
        - properties: \(propertiesDescription)
        - company: \(companyDescription)
        """
    }
}

// MARK: - Pending identify persistence

extension User {
    func toJson() -> String? {
        var dict: [String: Any] = [:]
        dict["userId"] = userId
        dict["properties"] = properties
        dict["company"] = company
        if let jsonData = try? JSONSerialization.data(withJSONObject: dict, options: .withoutEscapingSlashes) {
            return String(data: jsonData, encoding: .utf8)
        }
        return nil
    }

    /// A missing or undecodable pending identify falls back to an empty user.
    static func fromJson(_ jsonString: String) -> User {
        guard let jsonData = jsonString.data(using: .utf8) else {
            return User()
        }
        if let jsonDict = try? JSONSerialization.jsonObject(with: jsonData, options: []) as? [String: Any] {
            if let userId = jsonDict["userId"] as? String,
               let properties = jsonDict["properties"] as? [String: Any],
               let company = jsonDict["company"] as? [String: Any] {
                return User(userId: userId, properties: properties, company: company)
            }
        }
        return User()
    }
}

extension User: Encodable {
    enum CodingKeys: CodingKey {
        case userId
        case properties
        case company
    }

    /// Encode dynamic properties and company attributes independently, skipping values the encoder cannot represent.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)

        var propertiesAttributesContainer = container.nestedContainer(keyedBy: DynamicCodingKeys.self,
                                                                      forKey: .properties)
        try propertiesAttributesContainer.encodeSkippingInvalid(properties)

        var companyAttributesContainer = container.nestedContainer(keyedBy: DynamicCodingKeys.self,
                                                                   forKey: .company)
        try companyAttributesContainer.encodeSkippingInvalid(company)
    }
}

internal extension String {

    func toUser() -> User {
        return  User.fromJson(self)
    }
}
