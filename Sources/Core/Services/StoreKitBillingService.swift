import Foundation
import StoreKit
import UIKit

public enum StoreKitBillingError: LocalizedError {
    case productNotFound
    case failedVerification
    case userCancelled
    case pendingApproval

    public var errorDescription: String? {
        switch self {
        case .productNotFound: "El plan seleccionado no está disponible en este momento."
        case .failedVerification: "No se pudo verificar la firma criptográfica de Apple."
        case .userCancelled: "Compra cancelada."
        case .pendingApproval: "La compra está pendiente de aprobación (Pedir permiso)."
        }
    }
}

/// Implementación real de monetización con StoreKit 2 + persistencia idempotente en SQLite.
public actor StoreKitBillingService: BillingServiceProtocol {
    public static let productIDs = [
        "com.spanpane.yearly",
        "com.spanpane.lifetime"
    ]

    private let sqliteRepo: SQLiteLocalRepository?
    private var processedTransactionIDs: Set<UInt64> = []
    private var updatesTask: Task<Void, Never>?

    public init(sqliteRepo: SQLiteLocalRepository?) {
        self.sqliteRepo = sqliteRepo
    }

    public func startObservingTransactions(onUpdate: @escaping @Sendable (EntitlementState) -> Void) {
        guard updatesTask == nil else { return }
        updatesTask = Task.detached(priority: .background) { [weak self] in
            for await verificationResult in Transaction.updates {
                guard let self else { break }
                if let state = try? await self.handleVerifiedResult(verificationResult) {
                    onUpdate(state)
                }
            }
        }
    }

    public func loadAvailablePlans() async throws -> [PlanProduct] {
        let products = try await Product.products(for: Self.productIDs)
        if products.isEmpty {
            return Self.fallbackPreviewPlans
        }

        let order: [String: Int] = [
            "com.spanpane.yearly": 0,
            "com.spanpane.lifetime": 1
        ]

        return products
            .sorted { (order[$0.id] ?? 99) < (order[$1.id] ?? 99) }
            .map { product in
                let tier = Self.tier(for: product.id)
                let priceCents = NSDecimalNumber(decimal: product.price * 100).intValue
                let currency = product.priceFormatStyle.currencyCode
                return PlanProduct(
                    id: product.id,
                    tier: tier,
                    title: product.displayName,
                    subtitle: product.description,
                    formattedPrice: product.displayPrice,
                    priceCents: max(0, priceCents),
                    currency: currency,
                    badgeText: tier == .yearly ? "50 % DTO · 7 días gratis" : "50 % DTO"
                )
            }
    }

    public func currentEntitlement() async throws -> EntitlementState {
        var bestTier: SubscriptionTier = .none
        var latestExpiry: Date?

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result,
                  transaction.revocationDate == nil else {
                continue
            }
            let tier = Self.tier(for: transaction.productID)
            if Self.priority(of: tier) > Self.priority(of: bestTier) {
                bestTier = tier
                latestExpiry = transaction.expirationDate
            }
        }

        if bestTier == .none {
            if FeatureFlags.unlockAllProTemporarily {
                return EntitlementState(tier: .lifetime, status: .active, expiresAt: nil, lastVerifiedAt: Date())
            }
            return EntitlementState(tier: .freeTrial, status: .active, expiresAt: Calendar.current.date(byAdding: .day, value: 7, to: Date()))
        }

        return EntitlementState(
            tier: bestTier,
            status: .active,
            expiresAt: latestExpiry,
            lastVerifiedAt: Date()
        )
    }

    public func purchase(productID: String) async throws -> EntitlementState {
        let products = try await Product.products(for: [productID])
        guard let product = products.first else {
            throw StoreKitBillingError.productNotFound
        }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            return try await handleVerifiedResult(verification)
        case .userCancelled:
            throw StoreKitBillingError.userCancelled
        case .pending:
            throw StoreKitBillingError.pendingApproval
        @unknown default:
            throw StoreKitBillingError.failedVerification
        }
    }

    public func restorePurchases() async throws -> EntitlementState {
        try await AppStore.sync()
        return try await currentEntitlement()
    }

    @MainActor
    public static func openManageSubscriptions() async {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.session.role == .windowApplication }) else {
            return
        }
        try? await AppStore.showManageSubscriptions(in: scene)
    }

    private func handleVerifiedResult(_ verification: VerificationResult<Transaction>) async throws -> EntitlementState {
        guard case .verified(let transaction) = verification else {
            throw StoreKitBillingError.failedVerification
        }

        if !processedTransactionIDs.contains(transaction.id) {
            processedTransactionIDs.insert(transaction.id)
            let tier = Self.tier(for: transaction.productID)
            let status: EntitlementStatus = transaction.revocationDate == nil ? .active : .revoked
            let state = EntitlementState(
                tier: tier,
                status: status,
                expiresAt: transaction.expirationDate,
                lastVerifiedAt: Date()
            )
            if let sqliteRepo {
                try? await sqliteRepo.upsertEntitlementCache(
                    productID: transaction.productID,
                    entitlement: state,
                    priceCents: 0,
                    currency: transaction.currency?.identifier ?? "EUR",
                    transactionID: String(transaction.id)
                )
            }
        }

        await transaction.finish()
        return try await currentEntitlement()
    }

    private static func tier(for productID: String) -> SubscriptionTier {
        switch productID {
        case "com.spanpane.yearly": .yearly
        case "com.spanpane.lifetime": .lifetime
        default: .none
        }
    }

    private static func priority(of tier: SubscriptionTier) -> Int {
        switch tier {
        case .lifetime: 4
        case .yearly: 3
        case .weekly: 2
        case .freeTrial: 1
        case .none: 0
        }
    }

    private static let fallbackPreviewPlans: [PlanProduct] = [
        PlanProduct(
            id: "com.spanpane.yearly",
            tier: .yearly,
            title: "Plan Anual",
            subtitle: "Prueba gratuita de 7 días y renovación anual (-50 %)",
            formattedPrice: "7,49 €/año",
            priceCents: 749,
            badgeText: "50 % DTO · 7 días gratis"
        ),
        PlanProduct(
            id: "com.spanpane.lifetime",
            tier: .lifetime,
            title: "Licencia Permanente",
            subtitle: "Pago único sin suscripciones (-50 %)",
            formattedPrice: "12,49 €",
            priceCents: 1249,
            badgeText: "50 % DTO"
        )
    ]
}
