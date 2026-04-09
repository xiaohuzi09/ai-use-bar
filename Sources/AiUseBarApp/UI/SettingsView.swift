import SwiftUI
import AiUseBarCore

struct SettingsView: View {
    private let labelColumnWidth: CGFloat = 130

    @AppStorage(APIEndpointConfig.minimaxGroupIdKey) private var minimaxGroupId: String = APIEndpointConfig.defaultMinimaxGroupId
    @AppStorage(APIEndpointConfig.kimiScopesKey) private var kimiScopesText: String = ""
    @AppStorage(APIEndpointConfig.glmParamsKey) private var glmQueryParams: String = ""
    @State private var selectedProvider: AIProviderKind = .minimax
    @State private var minimaxKey: String = KeychainService.shared.read(account: "minimax_api_key") ?? ""
    @State private var kimiAuthorization: String = KeychainService.shared.read(account: KimiProvider.authorizationKeychainAccount) ?? ""
    @State private var glmKey: String = KeychainService.shared.read(account: "glm_api_key") ?? ""
    @State private var message: String = ""

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    headerSection
                    platformCard
                    parameterCard
                    footerSection
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
        }
        .frame(minWidth: 680, minHeight: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("设置")
                .font(.title2.weight(.semibold))
            Text("配置服务商与鉴权参数，保存后刷新即可生效。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var platformCard: some View {
        cardContainer(title: "服务商") {
            settingRow(label: "Provider") {
                Picker("", selection: $selectedProvider) {
                    ForEach(AIProviderKind.allCases) { provider in
                        Text(provider.rawValue).tag(provider)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
            }
        }
    }

    private var parameterCard: some View {
        cardContainer(title: "参数") {
            switch selectedProvider {
            case .minimax:
                settingRow(label: "API Key") {
                    SecureField("请输入 Minimax API Key", text: $minimaxKey)
                        .textFieldStyle(.roundedBorder)
                }
                settingRow(label: "Group ID") {
                    TextField("请输入 Minimax Group ID", text: $minimaxGroupId)
                        .textFieldStyle(.roundedBorder)
                }
            case .kimi:
                settingRow(label: "Authorization") {
                    SecureField("例如 Bearer <token>", text: $kimiAuthorization)
                        .textFieldStyle(.roundedBorder)
                }
                settingRow(label: "Scope") {
                    TextField("可选，逗号分隔，默认 FEATURE_CODING", text: $kimiScopesText)
                        .textFieldStyle(.roundedBorder)
                }
            case .glm:
                settingRow(label: "API Key") {
                    SecureField("请输入 GLM API Key", text: $glmKey)
                        .textFieldStyle(.roundedBorder)
                }
                settingRow(label: "Params") {
                    TextField("可选：查询参数", text: $glmQueryParams)
                        .textFieldStyle(.roundedBorder)
                }
            }
        }
    }

    private var footerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button("保存设置") {
                    saveSettings()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Spacer(minLength: 0)
            }

            if !message.isEmpty {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    @ViewBuilder
    private func settingRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: labelColumnWidth, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private func cardContainer<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
            content()
        }
        .padding(16)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.white.opacity(0.2), lineWidth: 1)
        )
    }

    private func saveSettings() {
        do {
            try KeychainService.shared.save(minimaxKey, for: "minimax_api_key")
            try KeychainService.shared.save(kimiAuthorization, for: KimiProvider.authorizationKeychainAccount)
            try KeychainService.shared.save(glmKey, for: "glm_api_key")
            message = "保存成功，刷新后生效"
        } catch {
            message = "保存失败: \(error.localizedDescription)"
        }
    }
}
