//
//  ItemModel.swift
//  AppSeed
//
//  Created by Claude on 29.07.2026.
//

import Foundation

struct ItemModel: Codable, Equatable {

    // MARK: - Properties
    let id: String
    let userId: String
    var title: String
    var note: String?
    var emoji: String?
    var isDone: Bool
    let createdAt: Date
    var updatedAt: Date

    enum CodingKeys: String, CodingKey {
        case id, title, note, emoji
        case userId = "user_id"
        case isDone = "is_done"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    // MARK: - Init
    init(
        id: String = UUID().uuidString.lowercased(),
        userId: String,
        title: String,
        note: String? = nil,
        emoji: String? = nil,
        isDone: Bool = false,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.userId = userId
        self.title = title
        self.note = note
        self.emoji = emoji
        self.isDone = isDone
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    // MARK: - Encode
    // An upsert updates only the keys it is sent; a cleared note or emoji must go out as null,
    // or the server keeps the old value. Synthesized Encodable skips nil keys.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(userId, forKey: .userId)
        try container.encode(title, forKey: .title)
        try container.encode(note, forKey: .note)
        try container.encode(emoji, forKey: .emoji)
        try container.encode(isDone, forKey: .isDone)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
    }
}
