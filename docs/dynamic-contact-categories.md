# Dynamic contact categories

Admins can use **Admin → Contacts → Add category**, then use the add-person
button by that category or **Add contact** to assign a number. Business
Contacts is created by the database migration. Empty new categories are
visible to admins only. Once a contact is saved, residents see the section
on the Important Numbers screen the next time it opens or refreshes.

Existing category codes, contacts, and the public contacts response are
unchanged. Water and Shuttle contacts still appear on their dedicated screens.
Older resident builds keep their original sections; residents need the updated
web or Android build once to see new sections. Future category additions don't
require an app update. Category rename and deletion are out of scope.

## Release checks

1. On a copy of the production SQL Server database, back up and apply the
   additive EF migration. Verify the six catalog entries and unchanged contact
   row counts. Release the compatible API before updating clients.
2. In a private test environment, sign in as admin, create a category, and
   save a synthetic contact. Verify it appears in the resident directory and
   confirm the business section is hidden while empty. Verify that a resident
   cannot create categories. Check previously published contacts on the old
   client as well.
3. Verify web and Android Internal Testing before a production rollout.
   Don't populate production with test contacts. Rolling back the app/API
   doesn't require dropping the additive table.
