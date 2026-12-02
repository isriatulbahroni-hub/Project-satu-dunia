class_name FuelTank
extends RefCounted
## Tangki bahan bakar: logika murni tanpa node, agar bisa diuji headless.
## Kendaraan mogok bila is_empty() bernilai true.
## Harga bahan bakar berasal dari server (antarmuka SPBU); kelas ini hanya
## menghitung kuotasi. Server yang menentukan uang sebenarnya.

var capacity_l: float
var level_l: float
var consumption_l_per_100km: float


func _init(p_capacity_l: float, p_consumption_l_per_100km: float, p_level_l: float = -1.0) -> void:
	capacity_l = maxf(p_capacity_l, 0.0)
	consumption_l_per_100km = maxf(p_consumption_l_per_100km, 0.0)
	if p_level_l < 0.0:
		level_l = capacity_l
	else:
		level_l = clampf(p_level_l, 0.0, capacity_l)


func is_empty() -> bool:
	return level_l <= 0.0


func space_l() -> float:
	return capacity_l - level_l


## Membakar bahan bakar untuk jarak yang ditempuh. load_factor 1.0 = normal;
## >1.0 untuk beban berat atau tanjakan. Mengembalikan liter yang benar-benar terpakai.
func consume_distance(distance_m: float, load_factor: float = 1.0) -> float:
	if distance_m <= 0.0 or is_empty():
		return 0.0
	var wanted := (distance_m / 1000.0) * (consumption_l_per_100km / 100.0) * maxf(load_factor, 0.0)
	var burned := minf(wanted, level_l)
	level_l -= burned
	return burned


## Mengisi tangki. Mengembalikan liter yang benar-benar masuk (dibatasi sisa ruang).
func fill(liters: float) -> float:
	if liters <= 0.0:
		return 0.0
	var added := minf(liters, space_l())
	level_l += added
	return added


func range_km(load_factor: float = 1.0) -> float:
	var per_km := (consumption_l_per_100km / 100.0) * maxf(load_factor, 0.0)
	if per_km <= 0.0:
		return INF
	return level_l / per_km


## Kuotasi biaya (rupiah, bilangan bulat) untuk sejumlah liter.
static func quote_cost(liters: float, price_per_liter_idr: int) -> int:
	return roundi(maxf(liters, 0.0) * float(maxi(price_per_liter_idr, 0)))
