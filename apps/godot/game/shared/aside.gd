class_name Aside
## Does work in another thread while the game goes on. Browsers have none, so there it has to be done a piece at a time instead: see
## `Pause`. Only for numbers that nobody else looks at until then, never for nodes.


static var _at_work := 0

static func is_busy() -> bool: return _at_work > 0

static func is_there() -> bool: return OS.has_feature('threads')


## Waits until `work` is done, and calls `meanwhile` with every frame until then.
static func run(work: Callable, meanwhile := Callable()) -> void:
	_at_work += 1
	var task := WorkerThreadPool.add_task(work)
	while not WorkerThreadPool.is_task_completed(task):
		if meanwhile.is_valid(): meanwhile.call()
		await (Engine.get_main_loop() as SceneTree).process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	_at_work -= 1
