import SwiftUI

/// Third-party notices the MIT license requires to ship with the app.
/// License text is verbatim from each package's LICENSE at the pinned
/// version and is deliberately not localized.
struct ThirdPartyNotice: Identifiable {
    let name: String
    let version: String
    let url: URL
    let copyright: String
    var id: String { name }

    static let all: [ThirdPartyNotice] = [
        ThirdPartyNotice(
            name: "ThinkingOrbs",
            version: "1.1.0",
            url: URL(string: "https://github.com/haplollc/ThinkingOrbs")!,
            copyright: """
            Copyright (c) 2026 Haplo LLC
            Copyright (c) 2026 Jakub Antalik (the original thinking-orbs designs and engine)
            """
        ),
        ThirdPartyNotice(
            name: "WhisperKit",
            version: "ba09449",
            url: URL(string: "https://github.com/argmaxinc/WhisperKit")!,
            copyright: "Copyright (c) 2024 argmax, inc."
        )
    ]

    static let mitLicense = """
    MIT License

    Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

    The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

    THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
    """
}

/// One package's full notice: name, link, copyright and license text.
struct ThirdPartyNoticeView: View {
    let notice: ThirdPartyNotice

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Link(destination: notice.url) {
                Text(verbatim: "\(notice.name) \(notice.version)")
                    .font(.headline)
            }
            Text(verbatim: notice.copyright)
                .font(.caption)
            Text(verbatim: ThirdPartyNotice.mitLicense)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
        }
    }
}

#if os(iOS)
/// Full-screen list pushed from Settings.
struct AcknowledgementsView: View {
    var body: some View {
        List(ThirdPartyNotice.all) { notice in
            ThirdPartyNoticeView(notice: notice)
                .padding(.vertical, 4)
        }
        .scrollContentBackground(.hidden)
        .liquidCrystalScreen()
        .navigationTitle("Acknowledgements")
    }
}
#endif
