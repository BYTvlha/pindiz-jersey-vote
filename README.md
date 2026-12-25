# Pindiz jersey vote 2027

Public vote on 14 home and away jerseys. The page is static and runs on GitHub Pages. Votes are stored in Supabase.

- `index.html`: the page
- `config.js`: Supabase project URL and publishable key
- `supabase/setup.sql`: creates the vote table and its two functions

Each device submits once (tracked by a random ID kept in the browser), with 1 to 3 different jerseys and a name. To remove a rude name, delete its row. To see or export every vote, open the `votes` table in the Supabase dashboard.
