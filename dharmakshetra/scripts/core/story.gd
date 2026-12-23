class_name Story
extends RefCounted
## Short scenes told between the acts, on the 3D stage. Voice files: story_<scene><n>.
## cast: [id, x, z, facing in degrees (0 = towards the camera), clip]. cam: [from, look at, to, look at].
## Deities are spoken of, never shown (see CONTRACT.md).

const SCENES := {
	"act1": [
		{"hi": "दण्डक वन के ऋषि पुकार उठे। रात में असुर उनके यज्ञ तोड़ते थे।", "en": "The sages of the Dandaka forest cried out. By night, asuras broke their sacred fires.",
			"cast": [["agastya", -0.75, 1.3, 150, "idle"], ["danava", 0.9, -0.4, -30, "attack"], ["pishacha", -0.5, -1.5, 5, "attack"], ["nagasura", 0.7, -2.2, -10, "idle"]],
			"cam": [Vector3(-1.6, 1.9, 6.2), Vector3(0, 0.9, -0.6), Vector3(0.8, 1.6, 5.2), Vector3(0, 0.9, -0.8)]},
		{"hi": "वृद्ध जटायु ने सीता को बचाने के लिए अकेले रावण से युद्ध किया था।", "en": "Old Jatayu once fought Ravana alone, to save Sita.",
			"cast": [["jatayu", -1.0, 0.5, 80, "attack"], ["ravana", 1.0, -0.4, -65, "attack"]],
			"cam": [Vector3(-0.7, 1.2, 4.6), Vector3(0, 1.2, 0), Vector3(0.4, 1.0, 4.6), Vector3(0, 1.3, 0)]},
		{"hi": "अब दो युगों के वीर इस पुकार पर एक साथ खड़े हैं।", "en": "Now the heroes of two ages answer the call together.",
			"cast": [["arjuna", 0.0, 0.9, 0, "idle"], ["angada", -0.95, 0.1, 10, "idle"], ["jatayu", 0.95, 0.1, -10, "idle"], ["bhima", -0.55, -1.3, 5, "idle"], ["jambavan", 0.6, -1.4, -5, "idle"]],
			"cam": [Vector3(0.6, 0.9, 3.9), Vector3(0, 1.0, 0), Vector3(0, 1.5, 5.6), Vector3(0, 1.0, -0.4)]}],
	"act2": [
		{"hi": "कुरुक्षेत्र। यहाँ कभी भाई ही भाई के सामने खड़े थे।", "en": "Kurukshetra. Here, brothers once stood against brothers.",
			"cast": [["arjuna", -1.15, 1.2, 75, "idle"], ["bhima", -1.25, -0.5, 75, "idle"], ["nakula", -1.35, -2.2, 75, "idle"], ["karna", 1.15, 1.2, -75, "idle"], ["ashwatthama", 1.25, -0.5, -75, "idle"], ["drona", 1.35, -2.2, -75, "idle"]],
			"cam": [Vector3(0, 3.4, 8.2), Vector3(0, 0.8, -0.6), Vector3(0, 2.2, 7.0), Vector3(0, 0.9, -0.6)]},
		{"hi": "अर्जुन का धनुष झुक गया। तब श्रीकृष्ण ने कहा: अपना कर्म करो, फल की चिंता मत करो।", "en": "Arjuna lowered his bow. Then Krishna told him: do your duty, and let go of its fruit.",
			"cast": [["arjuna", 0.0, 0.8, 25, "idle"]],
			"cam": [Vector3(1.7, 1.6, 4.0), Vector3(0, 1.0, 0.8), Vector3(0.7, 1.1, 3.3), Vector3(0, 1.05, 0.8)]},
		{"hi": "आज अर्जुन और कर्ण एक ही ओर खड़े हैं।", "en": "Today, Arjuna and Karna stand on the same side.",
			"cast": [["arjuna", -0.7, 0.6, 14, "victory"], ["karna", 0.7, 0.6, -14, "victory"], ["bhishma", 0.0, -1.3, 0, "idle"]],
			"cam": [Vector3(-0.5, 0.8, 3.7), Vector3(0, 1.0, 0.2), Vector3(0.3, 1.2, 4.8), Vector3(0, 1.05, 0)]}],
	"act3": [
		{"hi": "सागर ने राह रोकी, तो वानर सेना ने पत्थरों का सेतु बना दिया।", "en": "The sea barred the way, so the vanara host built a bridge of stone.",
			"cast": [["nila", -1.2, 1.8, 165, "cast"], ["angada", 0.1, 0.0, 180, "walk"], ["jambavan", 1.1, 1.5, 190, "walk"]],
			"cam": [Vector3(-2.2, 2.8, 7.2), Vector3(0, 0.9, -1.5), Vector3(-0.6, 2.2, 6.2), Vector3(0, 1.0, -2.0)]},
		{"hi": "अंगद ने रावण की सभा में पैर जमाया। कोई उसे हिला न सका।", "en": "Angada planted his foot in Ravana's court. No one could move it.",
			"cast": [["angada", 0.0, 1.3, 15, "victory"], ["danava", -0.85, -0.4, 35, "idle"], ["pishacha", 0.9, -0.4, -35, "idle"]],
			"cam": [Vector3(0.9, 1.5, 4.2), Vector3(0, 0.9, 0.4), Vector3(0.2, 1.4, 4.0), Vector3(0, 0.95, 0.4)]},
		{"hi": "सोने की दीवारों के पार, रावण खड़ा है।", "en": "Beyond the golden walls, Ravana stands.",
			"cast": [["ravana", 0.0, -1.2, 0, "cast"]],
			"cam": [Vector3(0, 0.5, 4.6), Vector3(0, 1.5, -1.2), Vector3(0, 0.7, 3.2), Vector3(0, 1.7, -1.2)]}],
	"end": [
		{"hi": "रावण गिर गया। सागर फिर शांत है।", "en": "Ravana has fallen. The sea is quiet again.",
			"cast": [["arjuna", -0.95, 0.4, 175, "idle"], ["karna", 0.05, 0.1, 180, "idle"], ["angada", 1.0, 0.5, 185, "idle"]],
			"cam": [Vector3(0.8, 1.9, 5.4), Vector3(0, 1.1, -1.5), Vector3(0, 2.6, 6.8), Vector3(0, 1.2, -2.0)]},
		{"hi": "हर घर में दीप जल उठे। वीर लौट आए हैं।", "en": "Lamps are lit in every home. The heroes have returned.",
			"cast": [["arjuna", -0.6, 0.9, 5, "victory"], ["karna", 0.6, 0.9, -5, "victory"], ["bhima", -1.35, -0.6, 10, "victory"], ["angada", 1.35, -0.6, -10, "victory"], ["bhishma", 0.0, -0.9, 0, "victory"], ["jambavan", 0.75, -2.2, 0, "victory"]],
			"cam": [Vector3(0, 0.9, 4.4), Vector3(0, 1.0, 0.2), Vector3(0, 1.8, 6.4), Vector3(0, 1.0, -0.2)]}],
}
