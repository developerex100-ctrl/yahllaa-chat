// The one-to-one write box is the kit's AppComposerBar (WhatsApp behaviour comes from it: empty = mic + camera + attach,
// words = send, the camera hides); the hold / slide-to-cancel / slide-up-to-lock microphone stays through micBuilder.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final src = File('lib/src/features/messages/presentation/messages/view/messages_page.dart').readAsStringSync();

  test('the composer and the reply preview sit in AppComposerBar with the hold-mic', () {
    expect(src, contains('AppComposerBar('));
    expect(src, contains('replyPreview: Column('));
    expect(src, contains('_ReplayBoxBody(name: widget.parameter.name'));
    expect(src, contains('ChatLinkPreviewBar(draft: _linkDraft)'));
    expect(src, contains('micBuilder: (_) => _MicHoldButton('));
    expect(src, contains('fieldOverride: rec.isRecording ? const VoiceBoxBody() : null'));
  });

  test('the buttons carry translated labels', () {
    for (final l in ['attachLabel: ChatStrings.composerAttach.tr()', 'cameraLabel: ChatStrings.composerCamera.tr()', 'sendLabel: ChatStrings.composerSend.tr()', 'micLabel: ChatStrings.composerMic.tr()']) {
      expect(src, contains(l));
    }
  });

  test('the old hand-built field is gone', () {
    expect(src, isNot(contains('AppTextField.styled')));
  });
}
