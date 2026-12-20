import Combine
import Foundation
import StoreKit

/// StoreKit 2：一枚 $0.99 的终身买断（`com.qgg.doclite.pro.lifetime`），没有订阅、没有续费。
@MainActor
final class StoreManager: ObservableObject {
    static let shared = StoreManager()

    static let proProductID = "com.qgg.doclite.pro.lifetime"

    @Published private(set) var isPro: Bool = false
    @Published private(set) var proProduct: Product? = nil
    @Published var isPurchasing: Bool = false
    @Published var errorMessage: String? = nil

    private var transactionListener: Task<Void, Never>? = nil

    init() {
        transactionListener = listenForTransactions()
        Task {
            await loadProducts()
            await updatePurchasedStatus()
        }
    }

    /// 调试期或离线时也能给出一个兜底价格显示。
    var displayPrice: String {
        proProduct?.displayPrice ?? "$0.99"
    }

    func clearError() {
        errorMessage = nil
    }

    func loadProducts() async {
        do {
            let products = try await Product.products(for: [Self.proProductID])
            proProduct = products.first { $0.id == Self.proProductID }
        } catch {
            errorMessage = L10n.f("Couldn't load the Pro product: %@", error.localizedDescription)
        }
    }

    func purchasePro() async -> Bool {
        if proProduct == nil {
            await loadProducts()
        }
        guard let product = proProduct else {
            errorMessage = L10n.t("Pro isn't available right now. Please try again in a moment.")
            return false
        }
        isPurchasing = true
        defer { isPurchasing = false }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try Self.checkVerified(verification)
                await transaction.finish()
                isPro = true
                errorMessage = nil
                return true
            case .userCancelled:
                return false
            case .pending:
                errorMessage = L10n.t("Your purchase is pending approval. Pro unlocks as soon as it's approved.")
                return false
            @unknown default:
                return false
            }
        } catch {
            errorMessage = L10n.f("Purchase failed: %@", error.localizedDescription)
            return false
        }
    }

    func restorePurchases() async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            try await AppStore.sync()
            await updatePurchasedStatus()
            if !isPro {
                errorMessage = L10n.t("This Apple ID hasn't purchased DocLite Pro.")
            } else {
                errorMessage = nil
            }
        } catch {
            errorMessage = L10n.f("Restore failed: %@", error.localizedDescription)
        }
    }

    func updatePurchasedStatus() async {
        var purchased = false
        for await result in Transaction.currentEntitlements {
            guard let transaction = try? Self.checkVerified(result) else { continue }
            if transaction.productID == Self.proProductID {
                purchased = true
                break
            }
        }
        isPro = purchased
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task {
            for await result in Transaction.updates {
                guard let transaction = try? Self.checkVerified(result) else { continue }
                await transaction.finish()
                await self.updatePurchasedStatus()
            }
        }
    }

    nonisolated private static func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }
}
