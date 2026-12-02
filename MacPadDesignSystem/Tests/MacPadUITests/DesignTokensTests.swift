import Testing
@testable import MacPadUI

@Test func lightModeContrastMeetsWCAG() {
    let p = MacPadPalette.light
    #expect(p.textPrimary.contrastRatio(against: p.canvasBg) >= 4.5)
    #expect(p.textSecondary.contrastRatio(against: p.statusBg) >= 4.5)
    #expect(p.gutterText.contrastRatio(against: p.gutterBg) >= 3.0)
    #expect(p.danger.contrastRatio(against: p.canvasBg) >= 4.5)
    #expect(p.synError.contrastRatio(against: p.canvasBg) >= 4.5)
}

@Test func darkModeContrastMeetsWCAG() {
    let p = MacPadPalette.dark
    #expect(p.textPrimary.contrastRatio(against: p.canvasBg) >= 4.5)
    #expect(p.textSecondary.contrastRatio(against: p.statusBg) >= 4.5)
    #expect(p.gutterText.contrastRatio(against: p.gutterBg) >= 3.0)
    #expect(p.danger.contrastRatio(against: p.canvasBg) >= 4.5)
    #expect(p.synError.contrastRatio(against: p.canvasBg) >= 4.5)
}

@Test func quietChromeLuminanceHierarchy() {
    #expect(MacPadPalette.light.canvasBg.relativeLuminance > MacPadPalette.light.chromeBg.relativeLuminance)
    #expect(MacPadPalette.dark.canvasBg != MacPadPalette.dark.chromeBg)
}

@Test func documentTabStateSemantics() {
    #expect(!DocumentTabState.unsavedEmpty.showsDirtyDot)
    #expect(DocumentTabState.unsavedDraft.showsDirtyDot)
    #expect(!DocumentTabState.fileClean.showsDirtyDot)
    #expect(DocumentTabState.fileDirty.showsDirtyDot)

    #expect(!DocumentTabState.unsavedEmpty.requiresCloseConfirmation)
    #expect(DocumentTabState.unsavedDraft.requiresCloseConfirmation)
    #expect(!DocumentTabState.fileClean.requiresCloseConfirmation)
    #expect(DocumentTabState.fileDirty.requiresCloseConfirmation)
}
