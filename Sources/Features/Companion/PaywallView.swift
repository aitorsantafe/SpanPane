import SwiftUI

/// S06 — Paywall comercial con planes, prueba gratuita y restauración de compras.
public struct PaywallView: View {
    @Bindable var coordinator: DesktopCoordinator
    @Environment(\.dismiss) private var dismiss

    @State private var selectedProductID: String?
    @State private var isPurchasing = false
    @State private var errorMessage: String?

    public init(coordinator: DesktopCoordinator) {
        self.coordinator = coordinator
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DesignTokens.Space.lg) {
                    heroSection

                    benefitsList

                    plansSection

                    if let errorMessage {
                        Text(errorMessage)
                            .font(DesignTokens.Typography.sm)
                            .foregroundStyle(DesignTokens.Colors.danger)
                            .multilineTextAlignment(.center)
                    }

                    PrimaryCTA(
                        coordinator.entitlement.isUnlocked && coordinator.entitlement.tier != .freeTrial
                            ? "Suscripción activa"
                            : "Comenzar prueba gratuita",
                        isLoading: isPurchasing,
                        isDisabled: selectedProductID == nil
                    ) {
                        Task { await runPurchase() }
                    }

                    HStack(spacing: DesignTokens.Space.md) {
                        Button("Restaurar compras") {
                            Task { await runRestore() }
                        }
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)

                        Text("•").foregroundStyle(DesignTokens.Colors.borderInput)

                        Button("Gestionar suscripción") {
                            Task { await StoreKitBillingService.openManageSubscriptions() }
                        }
                        .font(DesignTokens.Typography.xs)
                        .foregroundStyle(DesignTokens.Colors.textMuted)

                        Text("•").foregroundStyle(DesignTokens.Colors.borderInput)

                        Link("EULA", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                            .font(DesignTokens.Typography.xs)
                            .foregroundStyle(DesignTokens.Colors.textMuted)
                    }
                }
                .padding(DesignTokens.Space.md)
                .frame(maxWidth: DesignTokens.Layout.companionMaxWidth)
                .frame(maxWidth: .infinity)
            }
            .background(DesignTokens.Colors.bg.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                        .foregroundStyle(DesignTokens.Colors.accent)
                }
            }
            .onAppear {
                if selectedProductID == nil {
                    selectedProductID = coordinator.availablePlans.first?.id
                }
            }
        }
    }

    private var heroSection: some View {
        VStack(spacing: DesignTokens.Space.xs) {
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 44))
                .foregroundStyle(DesignTokens.Colors.accent)
            Text("Desbloquea el escritorio completo")
                .font(DesignTokens.Typography.xl)
                .foregroundStyle(DesignTokens.Colors.text)
                .multilineTextAlignment(.center)
            Text("Comprueba la compatibilidad con tu monitor durante 7 días sin coste antes de elegir un plan.")
                .font(DesignTokens.Typography.sm)
                .foregroundStyle(DesignTokens.Colors.textMuted)
                .multilineTextAlignment(.center)
        }
    }

    private var benefitsList: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.xs) {
            benefitRow("Resolución externa completa sin barras negras")
            benefitRow("Múltiples ventanas flotantes y pestañas simultáneas")
            benefitRow("Trackpad y teclado virtual + periféricos Bluetooth")
            benefitRow("Procesamiento 100% local en tu dispositivo")
        }
        .padding(DesignTokens.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DesignTokens.Colors.surface)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                .stroke(DesignTokens.Colors.border, lineWidth: 1)
        )
    }

    private func benefitRow(_ text: String) -> some View {
        HStack(spacing: DesignTokens.Space.xs) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(DesignTokens.Colors.success)
            Text(text)
                .font(DesignTokens.Typography.sm)
                .foregroundStyle(DesignTokens.Colors.text)
        }
    }

    private var plansSection: some View {
        VStack(spacing: DesignTokens.Space.xs) {
            ForEach(coordinator.availablePlans) { plan in
                let isSelected = selectedProductID == plan.id
                Button {
                    selectedProductID = plan.id
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(plan.title)
                                    .font(DesignTokens.Typography.baseSemibold)
                                    .foregroundStyle(DesignTokens.Colors.text)
                                if let badge = plan.badgeText {
                                    Text(badge)
                                        .font(DesignTokens.Typography.xs)
                                        .foregroundStyle(DesignTokens.Colors.onAccent)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(DesignTokens.Colors.accent)
                                        .clipShape(Capsule())
                                }
                            }
                            Text(plan.subtitle)
                                .font(DesignTokens.Typography.xs)
                                .foregroundStyle(DesignTokens.Colors.textMuted)
                        }
                        Spacer()
                        Text(plan.formattedPrice)
                            .font(DesignTokens.Typography.baseSemibold)
                            .foregroundStyle(DesignTokens.Colors.text)
                    }
                    .padding(DesignTokens.Space.md)
                    .background(isSelected ? DesignTokens.Colors.surfaceElevated : DesignTokens.Colors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: DesignTokens.Radius.lg))
                    .overlay(
                        RoundedRectangle(cornerRadius: DesignTokens.Radius.lg)
                            .stroke(isSelected ? DesignTokens.Colors.accent : DesignTokens.Colors.border, lineWidth: isSelected ? 2 : 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func runPurchase() async {
        guard let selectedProductID else { return }
        isPurchasing = true
        errorMessage = nil
        do {
            try await coordinator.purchasePlan(productID: selectedProductID)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
        isPurchasing = false
    }

    private func runRestore() async {
        isPurchasing = true
        errorMessage = nil
        do {
            try await coordinator.restorePurchases()
            if coordinator.entitlement.isUnlocked {
                dismiss()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        isPurchasing = false
    }
}
