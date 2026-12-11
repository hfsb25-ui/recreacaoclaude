-- Relatório da recreação passa a ser enviado pela função whatsapp-atendimento
-- (o envio direto do banco não chegava na Evolution).
GRANT EXECUTE ON FUNCTION public.build_recreation_report() TO service_role;

SELECT cron.unschedule(jobid) FROM cron.job WHERE jobname = 'relatorio-recreacao';
SELECT cron.schedule(
  'relatorio-recreacao',
  '0 * * * *',
  $job$
  SELECT net.http_post(
    url := 'https://exxcevxihbcgleopekvt.supabase.co/functions/v1/whatsapp-atendimento?relatorio=' || webhook_token,
    headers := '{"Content-Type": "application/json"}'::jsonb,
    body := '{}'::jsonb
  )
  FROM public.whatsapp_config
  WHERE is_active = true
  ORDER BY updated_at DESC
  LIMIT 1;
  $job$
);
