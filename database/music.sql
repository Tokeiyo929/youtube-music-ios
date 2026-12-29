-- Run in a transaction after deploying the keychain-based music API.
-- Retire the UID schema only where it has never stored personal data.
DO $$
BEGIN
  IF to_regclass('public.music_accounts') IS NOT NULL THEN
    LOCK TABLE public.music_accounts, public.music_sessions IN ACCESS EXCLUSIVE MODE;
    DELETE FROM public.music_sessions WHERE expires_at <= now();
    IF EXISTS (SELECT FROM public.music_accounts) OR EXISTS (SELECT FROM public.music_sessions) THEN
      RAISE EXCEPTION 'Active music accounts or sessions require migration';
    END IF;
    DROP VIEW IF EXISTS public.music_account_activity, public.music_account_queue, public.music_account_fields;
    DROP VIEW IF EXISTS public.music_account_playlists, public.music_account_songs;
    DROP TABLE public.music_accounts, public.music_sessions;
    DROP FUNCTION IF EXISTS public.music_clean_state();
    DROP FUNCTION IF EXISTS public.music_current_state(jsonb);
  END IF;
END $$;

-- The existing songs view only includes library entries. Include activity
-- on videos played from search or recommendations without saving them.
CREATE OR REPLACE VIEW public.music_library_activity AS
SELECT a.id AS library_id, v.video_id,
       coalesce(s.title, a.state->'local_liked_titles'->>v.video_id,
                a.state->'local_play_history_titles'->>v.video_id) AS title,
       s.video_id IS NOT NULL AS in_library,
       coalesce((a.state->'local_liked_bvids') ? v.video_id, false) AS liked,
       coalesce((a.state->'local_bilibili_fav_bvids') ? v.video_id, false) AS favorite,
       coalesce((a.state->'local_play_counts'->>v.video_id)::bigint, 0) AS play_count,
       to_timestamp((a.state->'local_play_history'->>v.video_id)::double precision) AS last_played,
       a.state->'local_play_history_parts'->>v.video_id AS last_cid,
       (a.state->'local_play_seconds'->>v.video_id)::double precision AS play_seconds
FROM public.music_libraries a
CROSS JOIN LATERAL (
  SELECT item->>'bvid' AS video_id FROM jsonb_array_elements(a.state->'library') item
  UNION SELECT jsonb_array_elements_text(a.state->'local_liked_bvids')
  UNION SELECT jsonb_array_elements_text(a.state->'local_bilibili_fav_bvids')
  UNION SELECT jsonb_object_keys(a.state->'local_play_counts')
  UNION SELECT jsonb_object_keys(a.state->'local_play_seconds')
  UNION SELECT jsonb_object_keys(a.state->'local_play_history')
) v
LEFT JOIN public.music_library_songs s ON s.library_id = a.id AND s.video_id = v.video_id;

CREATE OR REPLACE VIEW public.music_library_queue AS
SELECT a.id AS library_id, t.pos AS position, t.item->>'bvid' AS video_id,
       coalesce(t.item->>'videoTitle', t.item->>'title') AS title,
       t.pos - 1 = coalesce(
         CASE WHEN a.state->'local_queue_cursor'->>'id' = a.state->'local_queue_snapshot'->>'id'
              THEN (a.state->'local_queue_cursor'->>'index')::bigint END,
         (a.state->'local_queue_snapshot'->>'index')::bigint
       ) AS selected
FROM public.music_libraries a CROSS JOIN LATERAL
  jsonb_array_elements(a.state->'local_queue_snapshot'->'tracks') WITH ORDINALITY AS t(item, pos);

-- Inspect each synced field in pgAdmin without expanding large blobs.
CREATE OR REPLACE VIEW public.music_library_fields AS
SELECT a.id AS library_id, a.revision, a.updated_at, f.key AS field,
       jsonb_typeof(f.value) AS kind, pg_column_size(f.value) AS bytes,
       CASE WHEN jsonb_typeof(f.value) NOT IN ('object', 'array') THEN f.value END AS setting
FROM public.music_libraries a CROSS JOIN LATERAL jsonb_each(a.state) f;
