import SwiftUI

struct AboutScreen: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    LabeledContent("Version") { Text(version).foregroundStyle(.detail) }
                } header: {
                    Text("free | ad-free | open-source").foregroundStyle(.detail)
                } footer: {
                    Text("An open-source project using [LTA Data Mall](https://datamall.lta.gov.sg/content/datamall/en.html) to facilitate usage of public and private transport in Singapore.").foregroundStyle(.detail)
                }
                Section {
                    AboutLink(title: "Website", address: "sglandtransport.app", url: "https://sglandtransport.app")
                    AboutLink(title: "Twitter", address: "@sgltapp", url: "https://twitter.com/sgltapp")
                    AboutLink(title: "Facebook", address: "sglandtransportapp", url: "https://www.facebook.com/sglandtransportapp")
                    AboutLink(title: "GitHub", address: "sderungs99/sg-land-transport-native-apple", url: "https://github.com/sderungs99/sg-land-transport-native-apple")
                } header: {
                    Text("Official Links").foregroundStyle(.detail)
                }
                Section {
                    AboutLink(title: "Privacy Policy", address: "sglandtransport.app/about", url: "https://sglandtransport.app/about")
                }
            }
            .navigationTitle("SG Land Transport")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
    }
}

private struct AboutLink: View {
    let title: LocalizedStringKey
    let address: String
    let url: String

    var body: some View {
        if let destination = URL(string: url) {
            Link(destination: destination) {
                LabeledContent {
                    Text(address).foregroundStyle(.detail)
                } label: {
                    Label(title, systemImage: "arrow.up.right").foregroundStyle(Color.primary, .tint)
                }
            }
        }
    }
}
