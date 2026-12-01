-- KEYS[1] = cart:<cart_id>
-- ARGV: revision, user_id, last_device, items JSON, ttl seconds
local cached = redis.call('HGET', KEYS[1], 'revision')
if cached and tonumber(cached) > tonumber(ARGV[1]) then
  return 0
end
redis.call('DEL', KEYS[1])
redis.call('HSET', KEYS[1], 'revision', ARGV[1], 'user_id', ARGV[2],
           'last_device', ARGV[3], 'items', ARGV[4])
redis.call('EXPIRE', KEYS[1], tonumber(ARGV[5]))
return 1
