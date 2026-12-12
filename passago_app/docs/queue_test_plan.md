# Fair queue: test plan

Automated (run `flutter test test/queue_logic_test.dart`): selection rules,
exact ties, max skips, quota, ineligible drivers, breaks/rejoin, repeatability.

Manual (two phones + the ESP32 button, same terminal `demo_terminal_01`).
Firestore transactions, multi-phone and offline behaviour cannot be unit tested
here; do these before the presentation.

| # | Scenario | Steps | Expect |
|---|----------|-------|--------|
| 1 | Joins | Settings → Add Dummy Driver (set passengers + quota, "Join the terminal queue now" on) x4; also join with a real phone | Both phones show the same order |
| 2 | Quota priority | Spec example: 8/20, 5/15, 6/15 | D2 shows as Next |
| 3 | Max skips | Keep a high-completion driver first while others leave | Never shows more than 2 skips; goes next at 2 |
| 4 | Quota reached | Driver hits quota | Not Next, not counted in window |
| 5 | Break | Start break, end break, join again | Goes to end of line, skips back to 0 |
| 6 | Two phones dispatch | Press "Dispatch next driver (demo)" on both at once | One dispatches; the other says nobody/already done |
| 7 | Offline count | Airplane mode, press button 3 times, go online | Passenger total correct, no duplicates |
| 8 | Offline departure | Airplane mode, first passenger from queue, go online | Driver leaves the shared line after reconnect |
| 9 | Join offline | Airplane mode, try to join | Error shown (joining needs a connection) |

Known limits: joining and the demo dispatch need internet (arrival order and
dispatch are decided by the server). Rules in firestore.rules are demo-only.
