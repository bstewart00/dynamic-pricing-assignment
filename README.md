## Initial thoughts on the exercise, just based on my own experience and knowledge:
1. The exercise boils down to implementing caching, and defining error behavior. Conceptually simple but cache invalidation can be tricky..
2. Throughput requirements: 10000 requests per day isn't really that much and probably could be served by a single machine if designed well.
  - However I want to scale it further to still since it involves some interesting problems.
3. Sending some requests to the pricing API, I can see it simulates errors and sometimes hangs for 2 minutes.

## Rough outline of solution
1. (period, hotel, room) can form a cache key.
2. Implement a caching layer. Could be an in-memory cache on one machine, or Redis/Valkey (I would recommend Valkey these days for new projects, after the Redis OSS drama.)
  - Or both actually, as a further optimization. If we have multiple machines, they can have a local cache to optimize Redis traffic.
3. A problem I can see immediately is, what if 1000 requests come for the same cache key? We need to control this spike
  - In my current job, we delegate this to a third party CDN provider, but I understand the basics of how this would be done:
  - For these 1000 requests, we only want 1 of them to hit the underlying fetch, with the rest waiting for it to finish and use the cached result.
    - If this was JS or other languages, we basically want to store a Promise of the underlying fetch, and wait for it to finish
    - I did some research here because i'm not familiar with Ruby's concurrency libraries. Async Ruby https://socketry.github.io/async/index.html sounds good (and not thread-based)
4. Set a 5 min TTL on the cache. It could be longer, if we cache the expiration time along with it and the application checks.
  - The question is whether it would be useful to show prices older than 5 minutes. Even though this is the stated requirement, if the API is down maybe it would still be useful to show "Price 15 minutes ago was..."
5. Rate limit constraints
    - max 1000 requests per day on the model
    - API expected to serve at least 10000 requests per day
    - The model accepts an array
    - A naive solution here without batching, sending an array of 1 element each time, we cannot fetch prices for more than 1000 unique rooms/cache keys per day. Batching clearly needed.
    - I thought about the API needing to buffer requests internally.
    - If the API is synchronous, and the calling side is OK with some latency, we can insert a "buffer window", e.g. hold the request for up to 5 seconds, collecting parameters from various requests, then send this as a batch to the model. This could be adjusted based on the expected traffic and how much delay callers are willing to tolerate.
      - Implementing it is a little tricky. I basically imagine it as a shared array, we push the parameters and the timestamp.
      - Each time we push, we make a decision on whether to send or not. Could be based on the size of the list, probably more importantly based on the timestamp of the first element. If it has been waiting for X seconds already, we need to go now no matter how many we have in the batch.
      - A further optimization: requests for the same cache key can de-duplicated in this mini-buffer.
    - It is also possible to make the API fully async, returning with a job id to retrieve the price later. However since we don't want to return prices older than 5 minutes there's not a lot of room for extra overhead.
    - Whether it is async or an internal async buffer, variance in the model response time means there could be situations where we waited so long that the price is now older than 5 minutes. Can't really do anything about it except estimate average model fetch time. I would not return a successful response for this, but probably turn it into an error (that could include the stale price anyway). Model average response time could be measured dynamically at runtime for this purpose but I consider it out of scope here.
6. Error handling
  - I think requests to this service probably should have a timeout if the price API is down or slow.
    - Arbitrarily, I might set 30 seconds as a request max timeout. Buffer incoming requests for 10 seconds before sending to the model.
    - Holding requests for a long time does influence how many clients can hit a server at once.
  - Catch errors and normalize them to downstream clients
    - If we hit the rate limit, return 429.
  - On this API, there probably should be a rate limit for safety purposes but I would consider out of scope for this exercise.