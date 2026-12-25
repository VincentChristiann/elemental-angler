class_name StoryText
## Every line of the Coral Isles chapter. [speaker, line] pairs.

const MEET := {
	&"bram": [
		["Old Bram", "So you're the new one. Here. It's cracked, but it remembers how to fish."],
		["Old Bram", "See that bell frame? The Bell of Tides hung there. While it rang, you could walk to the boats on the backs of fish."],
		["", "He doesn't laugh, so perhaps it isn't a joke."],
		["Old Bram", "Six islands, six bells, all silent. Folk say it can't be undone. Folk say a lot."],
		["Old Bram", "If you want to try: go and look at the frame. And bring me something for supper now and then."],
	],
	&"nerissa": [
		["Nerissa", "New face! I'm Nerissa. I run the market boat, so be nice and pay full price."],
		["Nerissa", "Bram's been talking to you about bells, hasn't he? He only does that with people he likes."],
		["Nerissa", "...He hasn't done it in years."],
	],
}

const SALLOW_MEET := [
	["Mr. Sallow", "Forgive me. I watched your sale. You have a gift, and gifts should not be slowed by an empty purse."],
	["Mr. Sallow", "Five hundred coins. No interest. Repay me whenever it suits you... or whenever it suits me."],
	["", "A small grey ribbon is pinned to his coat."],
]

const RIBBON := [
	["", "Tied to the bell frame, fresh and dry: a grey ribbon."],
	["Old Bram", "...Leave that. Don't touch it."],
	["Old Bram", "It means someone's noticed you looking. The Quiet Tide, we called them, back when we called them anything."],
	["Old Bram", "A silent sea is worth money, child. Remember who's generous with it."],
]

## Four each: at 2, 4, 6 and 8 hearts.
const SCENES := {
	&"bram": [
		[["Old Bram", "Sit. Watch the bidder's eyebrows, not the paddle."],
			["Old Bram", "Up, they'll go once more. Flat, they're done. Knitted, they're bluffing."],
			["", "He practises all three at you until you're both crying with laughter."]],
		[["", "Bram walks the long way round, so as not to pass the bell frame."],
			["Old Bram", "Knees."],
			["", "His knees were fine a moment ago."]],
		[["", "He opens a salt-stained ledger on the dock. Every sale for fifty years, in small square writing."],
			["", "One page has been torn out."],
			["Old Bram", "Some sales you don't keep. You only keep them up here."]],
		[["Old Bram", "The page. 'Lot one: a bronze bell, from the people of Coral Isles.' My hammer. My voice."],
			["Old Bram", "A man paid more than the island made in ten years. I told myself it was only metal."],
			["Old Bram", "He wore a grey ribbon. He was young then. He has hardly aged enough."],
			["Old Bram", "I can't ring it. I haven't the right. Will you?"]],
	],
	&"nerissa": [
		[["Nerissa", "That's eight coins. No, twelve. No..."],
			["Nerissa", "I have never got a price wrong. Stop standing there looking like that."]],
		[["", "She unrolls a chart covered in little circles."],
			["Nerissa", "Places I will definitely go. Definitely. When the boat's paid off. And the roof. And..."],
			["Nerissa", "I've never been past the reef. Don't tell anyone."]],
		[["", "You row. She grips the sides so hard the wood creaks."],
			["", "The reef slides under you, and then there's nothing but blue."],
			["Nerissa", "Oh. Oh, it just keeps going."],
			["", "She laughs until she has to wipe her eyes, and doesn't let go of your sleeve all the way home."]],
		[["Nerissa", "I had a sister. She dived. One day she didn't come up where anyone was looking."],
			["Nerissa", "I wanted to leave to find somewhere she isn't missing."],
			["Nerissa", "I think I'd rather stay somewhere I'm happy. That's new. That's your fault."]],
	],
}

const CHAT := {
	&"bram": ["Fish don't bite for the impatient. They don't bite for the patient either, some days.",
		"I sold a boot once. Good price, too.", "Your line's fine. It's your shoulders that are wrong.",
		"Eat something hot. You look like a wet gull.", "There were whales off the point, when the bell rang."],
	&"nerissa": ["Buy something or compliment something. Those are the rules.",
		"Bram pays me in advice. You can't eat advice.", "The gulls stole my lunch. I respect it, honestly.",
		"If you catch an octopus with pearls, I want to be the first to know.", "Do you ever wonder what's past the reef? No reason."],
}

const THANKS := {
	&"bram": {"love": "Now that is a supper. You remembered an old man's weakness.", "like": "A good plain fish. Thank you.",
		"fine": "Kind of you. I'll find a use.", "no": "Hm. You keep that."},
	&"nerissa": {"love": "Is that... with the pearls? You ridiculous, wonderful person.", "like": "Oh, pretty. That's going nowhere near my stall.",
		"fine": "Stock! No, fine, a present. Thank you.", "no": "I sell these. All day. I smell of these."},
}

const COURT := [["", "You hold out the tide knot: two cords, one knot, the old way of asking."],
	["Nerissa", "...You know what this means here."],
	["Nerissa", "Of course you do, that's why your ears are red. Yes. Ask me again when you're sure."]]

const PROPOSE := [["", "You row out past the reef, where she once couldn't breathe, and ship the oars."],
	["", "The bell carries all the way out."],
	["Nerissa", "I was going to ask you. I had a whole speech. It had prices in it."],
	["Nerissa", "Yes. Obviously yes. Row us home."]]

const RING := [["", "You take the rope. It is heavier than any fish."],
	["", "The first stroke is flat and rusty. The second is not."],
	["", "Under the dock the water clears to the sand. Something silver moves, and then everything silver moves."],
	["Old Bram", "There she is."],
	["", "Far out, on a boat with grey sails, someone closes a ledger and begins a new page."],
	["", "Coral Isles is restored: the reef returns, the school reopens and the fish bite sooner here."]]
