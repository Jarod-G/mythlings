# Événements and Marché

| Decision | Source |
| --- | --- |
| Tabs: Équipe, Grimoire, Aventure, Événements, Marché, all always open (replaces the Puits and Boss tabs and every tab padlock of #219 / #317); the bar has no locked state left. | Human, #395 |
| Back from the Well, the Echo or the Titan returns to Événements, and the Well has a header back button (the hub of #395 is replaced by the event cards of #396). | #395 |
| The Événements badge shows while the Echo or the Titan has an attempt left; the Well counts no tries, so it never adds one. Marché has none until a shop has stock. | #395 |
| Event cards (`events.csv`, one row = one card, in order): the Well shows the next Guardian and floor and has no countdown (it never renews); Echo and Titan count down to their daily and weekly reset (redrawn every 20 s). A locked card keeps its silhouette and says "Bientôt" with the condition; rows without a screen (Balanced Titan, seasonal Well, limited events) are short "Bientôt" cards with the condition or a teaser. | #396 |
| Marché cards (`shops.csv`, one row = one card): catch-up shop (Écailles), unique relics (Éclats de Brume) and a seasonal teaser; the header shows the two shop currencies. A shop opens its `screen` once #391 / #392 fill it, until then the card is disabled and says "Bientôt". | #397 |
| Événements and Marché each have a "?" opening a Book chapter of the same name (`events`, `market`); the tutorials still start on the Well, Echo and Titan screens, reached through Événements; Android back from those screens returns to Événements (#395). | #398 |