import PDFKit
import SwiftUI

/// "Smlouvy a dokumenty": contracts, terms, price list and monthly statements.
struct DokumentyView: View {
    @Environment(BankStore.self) private var store

    var body: some View {
        ProfilPage(title: "Smlouvy a dokumenty") {
            ProfilCard(title: "Smlouvy") {
                docLink(.smlouva, subtitle: "\(store.mainAccount.product) · \(store.mainAccount.number)")
            }
            ProfilCard(title: "Podmínky a ceny") {
                docLink(.podminky, subtitle: "Platné od 1. 1. 2026")
                ProfilDivider()
                docLink(.sazebnik, subtitle: "Ceny služeb pro fyzické osoby")
            }
            ProfilCard(title: "Výpisy", footer: "Výpisy najdete vždy za uzavřené měsíce.") {
                let statements = ProfilDocument.recentStatements()
                ForEach(Array(statements.enumerated()), id: \.element) { index, doc in
                    if index > 0 { ProfilDivider() }
                    docLink(doc, subtitle: "\(store.mainAccount.name) · PDF")
                }
            }
        }
    }

    private func docLink(_ doc: ProfilDocument, subtitle: String) -> some View {
        NavigationLink(value: ProfilRoute.dokument(doc)) {
            ProfilIconRow(icon: doc.icon, accent: .gIndigo, title: doc.title, subtitle: subtitle)
        }
        .buttonStyle(.plain)
    }
}

/// Generated PDF in a PDFKit view with share.
struct DokumentDetailView: View {
    var document: ProfilDocument
    @Environment(BankStore.self) private var store
    @Environment(ProfilStore.self) private var profil
    @State private var fileURL: URL?
    @State private var pdf: PDFDocument?

    var body: some View {
        Group {
            if let pdf {
                ProfilPDFView(document: pdf)
                    .ignoresSafeArea(edges: .bottom)
            } else {
                VStack(spacing: GSpacing.m) {
                    ProgressView()
                    Text("Připravujeme dokument").font(.gCaption).foregroundStyle(Color.gTextSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color.gBackground.ignoresSafeArea())
        .navigationTitle(document.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let fileURL {
                    ShareLink(item: fileURL, preview: SharePreview(document.title)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("Sdílet dokument")
                }
            }
        }
        .task { build() }
    }

    private func build() {
        guard pdf == nil else { return }
        let data = ProfilPDFRenderer.render(document, store: store, profil: profil.data)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(document.fileName)
        try? data.write(to: url, options: .atomic)
        fileURL = url
        pdf = PDFDocument(data: data)
    }
}

struct ProfilPDFView: UIViewRepresentable {
    var document: PDFDocument

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.pageShadowsEnabled = true
        view.backgroundColor = UIColor(Color.gBackground)
        view.document = document
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document { view.document = document }
    }
}
