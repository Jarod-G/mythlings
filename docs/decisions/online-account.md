# Online account

| Decision | Source |
| --- | --- |
| The anonymous sign-in runs silently on opening and resume when `config/env.cfg` exists; no screen, no error shown. | #49 |
| The session (tokens) is a plain JSON file in the app's private storage, apart from the save. A refresh the server refuses starts a new anonymous account. | #49 |
| `HTTPRequest` is a node, so it lives in `scenes/net/`; `core/net/` takes it as a transport. | #49 |