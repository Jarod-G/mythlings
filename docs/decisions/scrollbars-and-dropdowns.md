# Scrollbars and dropdowns

| Decision | Source |
| --- | --- |
| Scrollbars are a 4 px gold-brown grabber without track, visible while the list moves, then gone after 0.6 s with a 0.3 s fade (at once with "reduce motion"). | #341 |
| Dropdowns look like buttons; their list is a rounded panel with 48 px rows, the choice marked by a gold dot. The Grimoire filters no longer size to their longest choice. | #341 |
| The monster sheet keeps the fading scrollbar and scrolls with an 8 px deadzone; a drag starting on a held button drops the hold, so scrolling never confirms an upgrade. | #577 |