# The LTA DataMall key

The app needs a key for live arrivals and for refreshing its bundled data. Tests and previews need none.

## Set up a Mac

Run this once per Mac and paste the key at the prompt. It covers every clone and worktree.

```bash
security add-generic-password -U -a datamall -s lta-datamall-api-key -w
```

Leave `-w` last and without a value. The prompt shows nothing while you type, and the key stays out of the shell history. `tools/lta.py` reads the same keychain item.

## Set up Xcode Cloud

Add an environment variable named `LTA_DATAMALL_API_KEY` to the workflow that archives, and mark it as secret. Only archive actions use it.

## Replace the key

1. Get a new key from LTA.
2. Run the setup command again on each Mac. The next build uses the new key, without a clean.
3. Change `LTA_DATAMALL_API_KEY` in Xcode Cloud.
4. Release a build with the new key. Installed versions keep the old one, so they lose live arrivals when LTA turns it off.

## What a build does without a usable key

`src/bundle-key.sh` runs in every build and writes the key to `DataMallKey.txt` in the app. A key is usable when it has at least 16 characters, all of them letters, digits or `+ / = -`.

| | Archive | Any other build |
|---|---|---|
| Missing, unreadable, empty or malformed key | Fails, and says how to fix it | Warns. The app shows "This build has no LTA DataMall key" instead of arrivals |
| Well-formed key that DataMall rejects | Not detected | Not detected |

If the keychain is locked, macOS asks for its password and the build waits for the answer.

## Threat model

| Where the key is | Protection |
|---|---|
| Mac, at rest | Encrypted in the login keychain |
| Mac, during a build | In the memory of the build script. Not in build settings, logs or process arguments |
| Mac, build products | Plain text in `DataMallKey.txt` in each app built with a key, in DerivedData, simulators and archives |
| Xcode Cloud, at rest | Apple stores secret variables encrypted and hides them in logs |
| Xcode Cloud, during an archive | Plain text in `src/ci_scripts/datamall-key`, in Apple's temporary build environment |
| Xcode Cloud, artifacts | Plain text in the archived app. Build and test artifacts do not have it |
| App to DataMall | In the `AccountKey` header, over HTTPS |

Protected against: committing the key, leaking it through logs, shell history or `ps`, leaving it in a source folder, and shipping an app without a key.

Accepted:

- Anyone with the app can extract the key. Only a proxy server would prevent that.
- Any program that runs as you can read the key with `security`, without a prompt.
- Anyone who can change the Xcode Cloud workflow or the scripts in this repository can read the key.
