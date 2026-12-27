package io.github.schotjechrisman.aiohome.voice

/** Decides how a text is read aloud: in which language, and in which parts. As the desktop tiger does it. */
object SpeechText {
    /** Shorter parts are read together with the next one. */
    private const val SHORTEST_PART = 40

    /** The voice loses its way in a longer one. */
    private const val LONGEST_PART = 200

    private val dutchWords = (
        "aan achter al alle alles als ben bent bij daar dan dat de deze die dit door een en er fout fouten geen gelukt " +
            "geslaagd goed goedemiddag goedemorgen goedenavond graag groen heb hebben hebt heeft het hoe hoeveel hoi ik ja je " +
            "jij jouw kan klaar kun kunt maar met mijn mislukt moet naar nee niet niets nieuw nieuwe nodig nog nu om onder ook " +
            "op over rood te tijd tot twee uit uur van vandaag veel vol voor waar wacht wat weer wel welke wil worden wordt " +
            "zijn zo zonder zullen"
        ).split(" ").toSet()
    private val englishWords = (
        "a after all an and are at be been but by can did do does done error errors every failed for from good has have " +
            "hello hi how i it its my new no not now of on or our passed please ready should that the there they this to was " +
            "we were what when which will with yes you your"
        ).split(" ").toSet()

    /** Spelling that is common in one and rare in the other, for texts of a few words. */
    private val dutchSpelling = Regex(
        "aa|uu|ij|sch|oe[dfgkmnprt]|eeu|eui|eur|ieu|kt$|[a-z]{2}gd$|^(op|af|uit|aan)ge|lijk|tje$|ooi|" +
            "(ge|be|ver|her|ont).*[dt]$|(at|act|ff|pt|ect)ie|ingen$|eerd$|[bdfgklmnprt]end$",
    )
    private val englishSpelling = Regex("th|sh|ing$|tion|[^e]ed$|ck|ough|wh|ea|ly$|ay|ry$|ty$")
    private val word = Regex("[\\p{L}\\p{N}]+")
    private val sentenceEnd = Regex("[.!?…]+[\"')\\]]*\\s+|\\n+")

    /** Dutch texts often have English words in them, so a tie is Dutch. */
    fun languageOf(text: String): String {
        val words = wordsOf(text)
        val dutch = words.sumOf { likeness(it, dutchWords, dutchSpelling) }
        val english = words.sumOf { likeness(it, englishWords, englishSpelling) }
        return if (dutch > 0 && dutch >= english) "nl" else "en"
    }

    /** Where the first part of a growing text ends, or null while its sentence is not finished. */
    fun endOfFirstPart(text: String): Int? =
        sentenceEnd.findAll(text).map { it.range.last + 1 }.firstOrNull { it >= SHORTEST_PART }

    /** Cuts a sentence that is too long after a comma, or else between words. */
    fun partsOf(sentence: String): List<String> {
        val parts = mutableListOf<String>()
        var rest = sentence.trim()
        while (rest.length > LONGEST_PART) {
            val end = pauseIn(rest.take(LONGEST_PART))
            parts += rest.take(end).trim()
            rest = rest.drop(end).trim()
        }
        return (parts + rest).filter(::canBeSpoken)
    }

    fun canBeSpoken(text: String): Boolean = wordsOf(text).isNotEmpty()

    private fun pauseIn(text: String): Int =
        listOf(", ", " ").map { text.lastIndexOf(it) }.firstOrNull { it >= SHORTEST_PART }?.plus(1) ?: text.length

    private fun likeness(word: String, words: Set<String>, spelling: Regex): Int =
        (if (word in words) 2 else 0) + (if (spelling.containsMatchIn(word)) 1 else 0)

    private fun wordsOf(text: String): List<String> = word.findAll(text.lowercase()).map { it.value }.toList()
}
