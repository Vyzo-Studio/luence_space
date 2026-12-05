-- Disposable QA ONLY.
CREATE TABLE public.haus_qa_sentinel(id integer PRIMARY KEY);
INSERT INTO public.haus_qa_sentinel VALUES (42);
INSERT INTO luence_membership_private.color7_assets(id,jpeg,width,height,actor) VALUES('00000000-0000-4000-8000-000000000141',decode('ffd8ffe0ffd9','hex'),1,1,'00000000-0000-4000-8000-000000000142');
INSERT INTO luence_membership_private.color7_entries(id,draft,published) VALUES('00000000-0000-4000-8000-000000000143','{}','{"visible":true,"archived":false,"bottle":"00000000-0000-4000-8000-000000000141"}');
SET ROLE anon;
DO $$ BEGIN IF public.luence_color7_image('00000000-0000-4000-8000-000000000141') IS NULL THEN RAISE EXCEPTION 'Baseline catalog image not accessible'; END IF; END $$;
RESET ROLE;
