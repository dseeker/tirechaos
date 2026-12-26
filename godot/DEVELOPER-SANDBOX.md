# Developer testing sandbox (desktop / Web keyboard)

Open the **in-game Main Menu** (F8 or the Main Menu button), or the Career Garage (G). With the game focused, type **CHAOSDEV** normally, without Enter, console access or a text field. The code is case-insensitive. The same code turns testing off.

The game returns to the career garage in a fresh session-only **DEV MODE / TEST SANDBOX**. All 15 genuine tire classes and all six mountains are immediately selectable; all ordinary mode cards remain accessible. Test arcade equips are available for the normal eligible car-and-heavier classes. Physical tire parameters, terrain, collision rules and targets are unchanged. The garage stays in Practice (no records); Career and Mastery are unavailable while testing.

The visible DEV MODE badge appears across navigation and gameplay. Enabling or disabling intentionally abandons the current attempt and reloads the scene. The sandbox does not load or write the persistent career profile, grant real medals or unlocks, or write Avalanche/trial score and layout records. Ordinary settings can still be saved as usual. Local diagnostic traces are not career records.

To exit, either type CHAOSDEV again in the menu/garage or reload the page/restart the game. Your real saved career and legitimate unlocks are restored. The eligible prior mountain, tire and tour are restored from in-memory selection context without rewriting the actual save. The code does not execute in normal gameplay, settings, or focused text inputs. No console, authentication or external service is involved.

QA: `godot --headless --path godot --script tests/developer_sandbox_state_qa.gd` with isolated userdata. Actual runtime/source 17/17 and full compact stable career keyboard → real garage → actual 4700kg legendary body → Highland → OFF restoration 12/12 passed under Godot headless. Standard QA registry runs all three suites. Exported Web browser QA separately types the code on/off before its untouched normal physical roll; hosted CI result pending. Headless checks do not claim a discrete GPU or browser playtest.

## Experimental world-preview coexistence

The v0.4 port preserves the ordinary separate Free Explore mode and its existing no-record behavior. Developer Practice retains real car-tier equip restrictions, and opt-in read-only livery preview allows all three cosmetic designs without earning or persisting them. Geographic Swiss/Everest navigation and session bridge remain supported. Current WIP pure source checks pass 13/13 plus 6/6 Free Explore/cosmetic coexistence; full WIP scene/browser run remains separate from the verified stable full keyboard flow.
