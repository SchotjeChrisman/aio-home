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

    fun find(text: String): List<Map<String, String>> {
        if (!isAllowed) return emptyList()
        val found = mutableListOf<Map<String, String>>()
        context.contentResolver.query(
            Uri.withAppendedPath(Contacts.CONTENT_FILTER_URI, Uri.encode(text)),
            arrayOf(Contacts._ID, Contacts.LOOKUP_KEY, Contacts.DISPLAY_NAME_PRIMARY),
            null,
            null,
            Contacts.DISPLAY_NAME_PRIMARY,
        )?.use { row ->
            while (row.moveToNext() && found.size < MOST) {
                found += mapOf(
                    "id" to Contacts.getLookupUri(row.getLong(0), row.getString(1)).toString(),
                    "name" to row.getString(2).orEmpty(),
                )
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
