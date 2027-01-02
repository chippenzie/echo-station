import SwiftUI

// MARK: - AboutSection

/// The About section of Settings. 
struct AboutSection: View {
    /// Version of the installed catalog; nil if the catalog could not be loaded.
    let catalogVersion: Int?

    var body: some View {
        Section {
            Group {
                entry {
                    Text("Echo Station is a tuner for archived 1960s and 1970s radio broadcasts.")
                }

                entry("Internet Archive attribution") {
                    Text("All broadcasts are streamed from the Internet Archive ([archive.org](https://archive.org)). Echo Station does not host, proxy, or transcode any audio.")
                    Text("Echo Station is not affiliated with or endorsed by the Internet Archive. If you enjoy the archive, you can donate to it from the Support section.")
                }

                entry("Takedown contact") {
                    Text("If you hold the rights to a recording and want it removed, open the Library tab, find the recording, open its details and tap \"Report\", then select \"Copyright Issue\" as the reason. Tell us which broadcast it is and describe your concern.")
                    Text("Reported recordings are removed from the catalog in a catalog update.")
                }

                entry("Credits") {
                    Text("App icon designed by Sadie Harlan.")
                }

                entry("App info") {
                    Text(verbatim: "Catalog version \(catalogVersion.map(String.init) ?? "unavailable")")
                    Text(verbatim: "App version \(Self.appVersion) (build \(Self.buildNumber))")
                }
            }
            .settingsRow()
        } header: {
            SettingsSectionHeader(title: "About")
        }
    }

    private func entry(_ title: String? = nil, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(.system(.subheadline, design: .monospaced, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
            }
            content()
                .font(.subheadline)
                .foregroundStyle(EchoTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // Full width, so the separators below short entries reach the side margin.
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
    }

    // MARK: Versions

    // Info.plist fills these from the MARKETING_VERSION and CURRENT_PROJECT_VERSION build settings.
    private static var appVersion: String { infoValue("CFBundleShortVersionString") }
    private static var buildNumber: String { infoValue("CFBundleVersion") }

    private static func infoValue(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "unknown"
    }
}
