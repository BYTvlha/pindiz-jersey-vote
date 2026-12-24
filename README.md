# Pindiz jersey vote 2027

Public vote on 13 home and away jerseys. The page is static and runs on GitHub Pages. Votes are stored in Supabase.

- `index.html`: the page
- `config.js`: Supabase project URL and publishable key
- `supabase/setup.sql`: creates the vote table and its two functions

One vote per browser. Voting again changes the earlier vote. To see or export every vote, open the `votes` table in the Supabase dashboard.
