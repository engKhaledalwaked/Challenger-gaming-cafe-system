update app_settings
set admin_password_hash = encode(digest('NEW_PASSWORD', 'sha256'), 'hex')
where true;

