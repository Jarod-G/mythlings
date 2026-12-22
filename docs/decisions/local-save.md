# Local save

| Decision | Source |
| --- | --- |
| The save is `user://save.dat`, with `.tmp` (write in progress) and `.bak` (previous save) beside it; load takes the first valid one in the order save, temporary, backup. | #31 |
| The encryption key ships in the app: it only stops casual editing. It is not tied to the device, so a restored phone backup keeps working. | #31 |
| An unreadable save with no valid copy starts a new game; the damaged file is kept as `.corrupt`. | #31 |
| A save from a newer game, in any of the three files, blocks loading and nothing is written. | #31 |
| The file is written synchronously after every `PlayerState.changed`. | #31 |