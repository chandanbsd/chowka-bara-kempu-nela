class_name Words
extends RefCounted
## Every word on screen, in English and Kannada.

static var language := "en"

const TEXT := {
	"title": ["Chowka Bara", "ಚೌಕಾಬಾರ"],
	"subtitle": ["Kempu Nela", "ಕೆಂಪು ನೆಲ"],
	"play_alone": ["Play alone", "ಒಬ್ಬರೇ ಆಡಿ"],
	"play_together": ["Play together here", "ಇಲ್ಲೇ ಒಟ್ಟಿಗೆ ಆಡೋಣ"],
	"play_online": ["Play online", "ಆನ್‌ಲೈನ್ ಆಡೋಣ"],
	"tap_to_change": ["Use the arrows to choose who plays", "ಯಾರು ಆಡಬೇಕು ಎಂದು ಬಾಣದಿಂದ ಆರಿಸಿ"],
	"online_about": ["Friends join with a six-letter code. No sign-up.", "ಗೆಳೆಯರು ಆರು ಅಕ್ಷರದ ಕೋಡ್‌ನಿಂದ ಸೇರಬಹುದು. ಖಾತೆ ಬೇಡ."],
	"make_room": ["Make a room", "ಕೋಣೆ ತೆರೆಯಿರಿ"],
	"join": ["Join", "ಸೇರಿ"],
	"enter_code": ["Have a code?", "ಕೋಡ್ ಇದೆಯೇ?"],
	"your_rooms": ["Your rooms", "ನಿಮ್ಮ ಕೋಣೆಗಳು"],
	"room_code": ["Send this code to your friends", "ಈ ಕೋಡ್ ಅನ್ನು ಗೆಳೆಯರಿಗೆ ಕಳುಹಿಸಿ"],
	"copy": ["Copy code", "ಕೋಡ್ ನಕಲಿಸಿ"],
	"copied": ["Copied", "ನಕಲಾಯಿತು"],
	"you": ["You", "ನೀವು"],
	"friend": ["Friend", "ಗೆಳೆಯರು"],
	"seat_free": ["Not here yet", "ಇನ್ನೂ ಬಂದಿಲ್ಲ"],
	"seat_here": ["Ready", "ಸಿದ್ಧ"],
	"away": ["away", "ಹೊರಗೆ"],
	"start_now": ["Start now with computers", "ಕಂಪ್ಯೂಟರ್ ಜೊತೆ ಈಗಲೇ ಶುರು"],
	"starts_when_full": ["The game starts when everyone is in", "ಎಲ್ಲರೂ ಬಂದ ಮೇಲೆ ಆಟ ಶುರು"],
	"connecting": ["Connecting...", "ಸಂಪರ್ಕಿಸುತ್ತಿದೆ..."],
	"reconnecting": ["Connection lost. Trying again...", "ಸಂಪರ್ಕ ಕಡಿದಿದೆ. ಮತ್ತೆ ಪ್ರಯತ್ನಿಸುತ್ತಿದೆ..."],
	"waiting_for": ["Waiting for %s", "%s ಆಟಕ್ಕೆ ಕಾಯುತ್ತಿದೆ"],
	"waiting_for_away": ["%s is away", "%s ಹೊರಗಿದ್ದಾರೆ"],
	"stand_in": ["Let the computer play for them", "ಅವರ ಬದಲು ಕಂಪ್ಯೂಟರ್ ಆಡಲಿ"],
	"leave_for_now": ["Leave for now", "ಸದ್ಯಕ್ಕೆ ಹೊರಡಿ"],
	"come_back": ["Your seat is kept. Come back from Play online.", "ನಿಮ್ಮ ಜಾಗ ಹಾಗೇ ಇರುತ್ತದೆ. ಆನ್‌ಲೈನ್ ಆಟದಿಂದ ಮರಳಿ ಬನ್ನಿ."],
	"asked_again": ["Waiting for the others", "ಉಳಿದವರಿಗಾಗಿ ಕಾಯುತ್ತಿದೆ"],
	"error_unreachable": ["Can't reach the game server. Check your internet and try again.", "ಸರ್ವರ್ ಸಿಗುತ್ತಿಲ್ಲ. ಇಂಟರ್ನೆಟ್ ನೋಡಿ ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ."],
	"error_no_room": ["No room has that code. Check it with your friend.", "ಆ ಕೋಡ್‌ನ ಕೋಣೆ ಇಲ್ಲ. ಗೆಳೆಯರನ್ನು ಕೇಳಿ ನೋಡಿ."],
	"error_full": ["That room is already full.", "ಆ ಕೋಣೆ ತುಂಬಿದೆ."],
	"error_started": ["That game has already started.", "ಆ ಆಟ ಆಗಲೇ ಶುರುವಾಗಿದೆ."],
	"error_not_yours": ["Your seat in that room is gone.", "ಆ ಕೋಣೆಯಲ್ಲಿ ನಿಮ್ಮ ಜಾಗ ಈಗ ಇಲ್ಲ."],
	"error_elsewhere": ["You opened this game somewhere else.", "ಈ ಆಟವನ್ನು ಬೇರೆ ಕಡೆ ತೆರೆದಿದ್ದೀರಿ."],
	"error_busy": ["Too many tries. Wait a minute and try again.", "ತುಂಬಾ ಸಲ ಪ್ರಯತ್ನಿಸಿದ್ದೀರಿ. ಒಂದು ನಿಮಿಷ ಬಿಟ್ಟು ನೋಡಿ."],
	"error_bad_request": ["Something went wrong. Update the game and try again.", "ಏನೋ ತಪ್ಪಾಗಿದೆ. ಆಟವನ್ನು ಅಪ್‌ಡೇಟ್ ಮಾಡಿ ನೋಡಿ."],
	"phrase_0": ["Chowka!", "ಚೌಕ!"],
	"phrase_1": ["Bara!", "ಬಾರ!"],
	"phrase_2": ["Bravo!", "ಭಲೇ!"],
	"phrase_3": ["Oh no!", "ಅಯ್ಯೋ!"],
	"phrase_4": ["Play quickly!", "ಬೇಗ ಆಡಿ!"],
	"phrase_5": ["Watch out!", "ಹುಷಾರ್!"],
	"continue": ["Continue game", "ಆಟ ಮುಂದುವರಿಸಿ"],
	"players": ["Who is playing?", "ಯಾರು ಆಡುತ್ತಾರೆ?"],
	"rules": ["House rules", "ಮನೆಯ ನಿಯಮಗಳು"],
	"start": ["Start game", "ಆಟ ಶುರು"],
	"back": ["Back", "ಹಿಂದೆ"],
	"resume": ["Back to the game", "ಆಟಕ್ಕೆ ಹಿಂದಿರುಗಿ"],
	"leave": ["Leave game", "ಆಟ ಬಿಡಿ"],
	"sound_on": ["Sound on", "ಶಬ್ದ ಇದೆ"],
	"sound_off": ["Sound off", "ಶಬ್ದ ಇಲ್ಲ"],
	"other_language": ["ಕನ್ನಡ", "English"],
	"person": ["Person", "ವ್ಯಕ್ತಿ"],
	"computer_0": ["Computer, gentle", "ಕಂಪ್ಯೂಟರ್, ಸುಲಭ"],
	"computer_1": ["Computer, steady", "ಕಂಪ್ಯೂಟರ್, ಮಧ್ಯಮ"],
	"computer_2": ["Computer, sharp", "ಕಂಪ್ಯೂಟರ್, ಕಠಿಣ"],
	"nobody": ["Nobody", "ಯಾರೂ ಇಲ್ಲ"],
	"seat_0": ["Tamarind", "ಹುಣಸೆ"],
	"seat_1": ["Bangles", "ಬಳೆ"],
	"seat_2": ["Buttons", "ಗುಂಡಿ"],
	"seat_3": ["Pebbles", "ಕಲ್ಲು"],
	"shake": ["Hold the shells to shake them, let go to throw", "ಕವಡೆ ಹಿಡಿದು ಕುಲುಕಿ, ಬಿಟ್ಟು ಎಸೆಯಿರಿ"],
	"again": ["Throw again", "ಮತ್ತೆ ಎಸೆಯಿರಿ"],
	"choose": ["Choose a piece to move", "ನಡೆಸಲು ಕಾಯಿ ಆರಿಸಿ"],
	"choose_value": ["Pick a throw, then a piece", "ಎಸೆತ ಆರಿಸಿ, ಆಮೇಲೆ ಕಾಯಿ"],
	"stuck": ["No piece can move", "ಯಾವ ಕಾಯಿಯೂ ನಡೆಯುವುದಿಲ್ಲ"],
	"forfeit": ["Three in a row! Throws lost", "ಸತತ ಮೂರು! ಎಸೆತಗಳು ಹೋದವು"],
	"thinking": ["%s is playing", "%s ಆಡುತ್ತಿದೆ"],
	"turn": ["%s to throw", "%s ಸರದಿ"],
	"value_1": ["One", "ಒಂದು"],
	"value_2": ["Two", "ಎರಡು"],
	"value_3": ["Three", "ಮೂರು"],
	"value_4": ["Chowka!", "ಚೌಕ!"],
	"value_8": ["Bara!", "ಬಾರ!"],
	"kadi": ["Kadi!", "ಕಡಿ!"],
	"kadi_mark": ["kadi", "ಕಡಿ"],
	"inner_open": ["Kadi! The inner ring is open", "ಕಡಿ! ಒಳಮನೆ ತೆರೆಯಿತು"],
	"win": ["%s wins!", "%s ಗೆದ್ದಿತು!"],
	"play_again": ["Play again", "ಮತ್ತೆ ಆಡೋಣ"],
	"together": ["Move the pair", "ಜೋಡಿ ನಡೆಸಿ"],
	"rule_kadi_required": ["Capture once before going inside", "ಒಳಗೆ ಹೋಗಲು ಒಂದು ಕಡಿ ಬೇಕು"],
	"rule_exact_finish": ["Exact throw to reach the centre", "ನಡುಮನೆಗೆ ಸರಿಯಾದ ಎಸೆತ ಬೇಕು"],
	"rule_three_bonus_forfeit": ["Three bonus throws in a row are lost", "ಸತತ ಮೂರು ಚೌಕ ಬಾರ ಬಿದ್ದರೆ ನಷ್ಟ"],
	"rule_entry_needs_bonus": ["Chowka or bara to bring a piece in", "ಕಾಯಿ ಇಳಿಸಲು ಚೌಕ ಅಥವಾ ಬಾರ ಬೇಕು"],
	"rule_pairs": ["Two on a square make a pair (gatti)", "ಒಂದೇ ಮನೆಯಲ್ಲಿ ಎರಡು ಕಾಯಿ ಗಟ್ಟಿ"],
	"yes": ["Yes", "ಹೌದು"],
	"no": ["No", "ಇಲ್ಲ"],
}


static func say(key: String, value: Variant = null) -> String:
	var line: String = TEXT[key][1 if language == "kn" else 0]
	return line % value if value != null else line


static func number(value: int) -> String:
	if language != "kn":
		return str(value)
	var out := ""
	for digit in str(value):
		out += String.chr(0x0CE6 + digit.to_int())
	return out
