//
//  AppleReauthorizationDelegate.swift
//  AppSeed
//
//  Created by Claude on 10.11.2026.
//

import UIKit
import AuthenticationServices

// Asks Apple again for the signed-in account and hands back only the authorizationCode — what
// revoke-apple-token exchanges for the token it revokes. No Supabase sign-in happens here.
final class AppleReauthorizationDelegate: NSObject {

    enum ReauthorizationError: Error {
        case missingAuthorizationCode
    }

    // MARK: - Properties
    private let completion: (Result<String, Error>) -> Void

    // MARK: - Init
    init(completion: @escaping (Result<String, Error>) -> Void) {
        self.completion = completion
    }
}

// MARK: - ASAuthorizationControllerDelegate
extension AppleReauthorizationDelegate: ASAuthorizationControllerDelegate {

    func authorizationController(controller: ASAuthorizationController,
                                 didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let codeData = credential.authorizationCode,
              let code = String(data: codeData, encoding: .utf8) else {
            completion(.failure(ReauthorizationError.missingAuthorizationCode))
            return
        }
        completion(.success(code))
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        SupabaseAppleAuthorizationDelegate.logSIWAError(error, stage: "Apple reauthorization")
        completion(.failure(error))
    }
}

// MARK: - Presentation Anchor
extension AppleReauthorizationDelegate: ASAuthorizationControllerPresentationContextProviding {

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow }) ?? UIWindow()
    }
}
