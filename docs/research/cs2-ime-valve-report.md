# CS2 on Windows hides inline composition and candidates for Weasel

Counter-Strike 2 build `27459479` on Windows 10 22H2 discovers the Simplified Chinese Weasel TSF profile and accepts committed Chinese text. During composition, a small Windows composition bar appears in the upper left of the screen. The chat box has no inline preedit or candidate list. Microsoft Pinyin displays both in the same chat box during the same local practice session.

## Repro

1. Install [Rime Weasel 0.17.4](https://github.com/rime/weasel/releases/tag/0.17.4) and enable Weasel and Microsoft Pinyin. Use the same Rime scheme in both the desktop and game tests. A full Pinyin scheme makes `nihao` a convenient test input.
2. Start CS2 in Steam Offline Mode with `-insecure`, enter a local practice map, and press `Y` to focus all chat.
3. Select Weasel in Chinese mode and type `nihao`. Observe the composition bar at the upper left and the empty chat field. Press Space and confirm that 你好 appears in the chat field.
4. Clear the field, switch to Microsoft Pinyin, and repeat. The preedit is inline and nine numbered candidates appear above the chat field on the tested installation.

The Weasel behavior also reproduces with Nightly `0.17.4.102.fc26b97` and an x64 diagnostic build that publishes TSF candidates even when text layout is unavailable. A standalone program using the same SDL3 build receives candidate events from both IMEs. [Weasel report #1664](https://github.com/rime/weasel/issues/1664)

## Compatibility finding

The game's `ime_installed_names` output identifies both profiles as language `0x0804`, with the descriptions 小狼毫 and 微软拼音. Both profiles advertise TSF UI-less support. The Valve-signed `imemanager.dll` from this build has a compatibility lookup by input method name. Its table includes 微软拼音 and has no entry for 小狼毫 or Weasel. The same symptom has been reported for another third-party TSF IME in Dota 2. [Dota 2 discussion #33909](https://github.com/ValveSoftware/Dota2-Gameplay/discussions/33909)

The tester confirmed that CS2 works when the existing Weasel profile description is changed to 拼音输入法, a name present in this build's compatibility table. This test keeps the registered text service and profile IDs the same.

An immediate compatibility fix would be to recognize the existing Weasel descriptions 小狼毫 and Weasel for Simplified Chinese. A general fix would let the chat UI consume candidates from third-party IMEs that provide the standard candidate interfaces, or let Windows and the IME display their own candidate UI when the game cannot render it. The acceptance test is that Weasel shows a visible list while typing in chat, Space commits the selected Chinese text once, and Escape dismisses the list. Microsoft Pinyin should continue to behave as it does in the comparison above.
