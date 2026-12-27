import SwiftUI
import AnytypeCore

struct EmbedContentData: Equatable, Hashable {
    let icon: ImageAsset
    let processorName: String
    let hasContent: Bool
    let url: URL?
    let latex: String?
    
    var text: String {
        if hasContent {
            return url.isNil ? Loc.Embed.Block.Content.title(processorName) : Loc.Embed.Block.Content.Url.title(processorName)
        } else {
            return Loc.Embed.Block.Empty.title(processorName)
        }
    }
}

struct EmbedContentView: View {

    @Bindable var model: EmbedContentViewModel
    
    var body: some View {
        if FeatureFlags.renderLatexBlocks, let latex = model.data.latex, LatexRenderRequest.canRender(latex) {
            LatexBlockView(formula: latex) { placeholder }
        } else {
            placeholder
        }
    }

    private var placeholder: some View {
        HStack(spacing: 0) {
            icon
            
            Spacer.fixedWidth(12)
            
            AnytypeText(model.data.text, style: .relation2Regular)
                .foregroundStyle(Color.Text.secondary)
            
            if model.data.url.isNotNil {
                Spacer()
                StandardButton(
                    Loc.open,
                    style: .primaryXSmall,
                    action: { model.onOpenTap() }
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.Shape.transparentTertiary)
        .clipShape(.rect(cornerRadius: 16))
        .safariSheet(url: $model.safariUrl)
    }
    
    private var icon: some View {
        Image(asset: model.data.icon)
            .frame(width: 40, height: 40)
            .background(Color.Shape.transparentSecondary)
            .clipShape(.rect(cornerRadius: 8))
    }
}
