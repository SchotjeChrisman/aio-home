package io.github.schotjechrisman.aiohome.screens

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.ContactsContract.Contacts

/** Finds people by name. Without permission it finds nobody. */
class PhoneContacts(private val context: Context) {
    val isAllowed: Boolean
        get() = context.checkSelfPermission(Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED

    fun find(text: String): List<Map<String, String>> =
        if (isAllowed) read(Uri.withAppendedPath(Contacts.CONTENT_FILTER_URI, Uri.encode(text)), Contacts.DISPLAY_NAME_PRIMARY)
        else emptyList()

    /**
     * The people in [used], then favourites, then who was changed last. Android itself no longer
     * tells apps who is contacted most.
     */
    fun suggest(used: List<String>): List<Map<String, String>> {
        if (!isAllowed) return emptyList()
        // Contacts get other numbers when they are joined or synchronised; this finds them again.
        val known = used.take(MOST).mapNotNull { Contacts.lookupContact(context.contentResolver, Uri.parse(it)) }
        val others = read(Contacts.CONTENT_URI, "${Contacts.STARRED} DESC, ${Contacts.CONTACT_LAST_UPDATED_TIMESTAMP} DESC")
        return (known.flatMap { read(it, null) } + others).distinct().take(MOST)
    }

    private fun read(place: Uri, order: String?): List<Map<String, String>> {
        val found = mutableListOf<Map<String, String>>()
        context.contentResolver.query(
            place,
            arrayOf(Contacts._ID, Contacts.LOOKUP_KEY, Contacts.DISPLAY_NAME_PRIMARY),
            null,
            null,
            order,
        )?.use { row ->
            while (row.moveToNext() && found.size < MOST) {
                val name = row.getString(2) ?: continue
                found += mapOf("id" to Contacts.getLookupUri(row.getLong(0), row.getString(1)).toString(), "name" to name)
            }
        }
        return found
    }

    /** In the phone's own contacts app. */
    fun open(id: String) =
        context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(id)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))

    private companion object {
        const val MOST = 8
    }
}
