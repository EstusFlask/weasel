# Publish host-managed TSF candidates without waiting for text layout

An application that takes responsibility for the TSF candidate UI can currently receive `BeginUIElement` and still get no candidates. When the text store reports `TS_E_NOLAYOUT` or a zero rectangle, Weasel holds the Rime response for a later caret-position update. If layout stays unavailable, `UpdateUIElement` never publishes the candidate list even though pressing Space commits the selected text.

Flush the pending candidate response when a registered TSF UI element is managed by the host. Keep the existing caret positioning and popup behavior for applications where Weasel draws its own candidates.

## Reproduction

The independent TSF editor uses an `ITfUIElementSink` which sets `pbShow=FALSE`. Its text store can return a normal rectangle, `TS_E_NOLAYOUT`, or a zero rectangle. Type `nihao` and press Space. With Nightly `0.17.4.102.fc26b97` on Windows 10 22H2, the editor receives candidates with a normal rectangle. With either unavailable geometry result the count stays at zero up to the commit, and the editor still receives `你好`. The probe checks both TSF notifications and the text in its editor. [Microsoft TSF UI-less mode](https://learn.microsoft.com/en-us/windows/win32/tsf/uiless-mode-overview) · [Text store geometry contract](https://learn.microsoft.com/en-us/windows/win32/api/textstor/nf-textstor-itextstoreacp-gettextext)

CS2 still reproduces its missing candidate list with this patch installed. The scope of this change is the missing-layout failure in the independent TSF editor. See the [CS2 retest](weasel-counter-strike.md#补丁版复测) for the game-side compatibility findings.

## Verification

Built the x64 Release DLL and ran it through the same TSF editor. With `pbShow=FALSE`, both missing-layout cases now deliver ten candidate updates and report eight candidates before commit. Normal layout still delivers ten updates. Weasel's popup stays hidden in all three cases. Re-running the `TS_E_NOLAYOUT` case with the original Nightly DLL returns to zero updates.

With `pbShow=TRUE`, the original and patched DLLs both show Weasel's popup when the text store returns normal geometry, and both keep it hidden when layout is unavailable. All cases commit `你好` and end the TSF UI element. Each DLL was loaded only in the test process using registration-free COM. [TSF probe instructions](weasel-counter-strike.md)
