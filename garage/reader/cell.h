/*
 * cell.h - part of garaged: about how warm the battery of the e-2008 is. The car does not say it, so it is worked out, and the pages mark it so. It decides how fast the
 * battery can be charged (car/qml/Charge.js).
 *
 * The battery is a heavy block (0.1 kWh for each degree) that hardly notices the air: the difference to the outside goes down to a third in 16 hours of standing, in 8 of driving.
 * Its own resistance warms it: 0.1 ohm at 20 degrees, twice as much 25 degrees below, at 395 V. Above 30 degrees the car cools it. While the NAC was off, the outside temperature
 * lay between that of the last time and that of now, and what was charged in between has warmed it.
 *
 * These numbers are those of such batteries in general, nothing in this car confirms them yet: a few degrees off is normal. The first time it begins with the outside temperature.
 *   DATA/cell.txt   temperature of the battery, outside, the car's own clock in minutes (-1 = not heard), the NAC's clock
 */
#define CELL_KWH 0.1                                             /* for one degree */
static struct { double temp, outside, wall; int min, soc, on, waits; } cell;               /* on: worked out for now; before that: as it was the last time. outside = -99: there was no last time */

static double warms(double kw, double temp) { double i = kw / 0.395; return i * i * 0.1 * pow(2, (20 - temp) / 25) / 1000; }        /* kW of heat inside, for so many kW going in or out */
static void cell_step(double hours, double kw, double outside, double calm) {              /* calm: hours after which a third of the difference is left */
    for (double h; hours > 0; hours -= h) {
        h = fmin(hours, 0.25);
        double cooled = fmax(0, cell.temp - 30) * 2;             /* degrees an hour */
        cell.temp += (warms(kw, cell.temp) / CELL_KWH - (cell.temp - outside) / calm - cooled) * h;
    }
}
static void cell_second(void) {                                  /* once a second, while the car is awake */
    if (kind != ELECTRIC || strcmp(like, "e2008") || !known(F_TEMP) || silent) return;
    double outside = val[F_TEMP] * 0.5 - 40, kw = power_known() ? (int)val[F_KW] - 50 : charging() ? cable_kw() : en.kw;
    if (!cell.on || (car_min >= 0 && cell.min >= 0 && car_min - cell.min > 5)) {           /* the first word, or the first after a sleep: how long was it away, and what came in meanwhile */
        if ((car_min < 0 || !known(F_SOC)) && ++cell.waits < 30) return;
        cell.on = 1;
        if (cell.outside < -90) cell.temp = outside;
        else {
            double hours = (car_min >= 0 && cell.min >= 0 ? (car_min - cell.min) * 60.0 : wall() - cell.wall) / 3600;
            double came = known(F_SOC) && cell.soc > 0 ? ((int)val[F_SOC] - cell.soc) * FULL_KWH / 100 : 0;
            hours = hours > 0 ? fmin(hours, 24 * 60) : 0;
            if (came > 1 && hours > 0.05) { double full = fmin(hours, came / 7); cell_step(full, came / full, outside, 16); hours -= full; }       /* at home, or faster if there was no time for that */
            cell_step(hours, 0, (outside + cell.outside) / 2, 16);
        }
    }
    cell_step(1 / 3600.0, fabs(kw), outside, speed() > 0 ? 8 : 16);
    cell.temp = fmax(-40, fmin(60, cell.temp));
    cell.outside = outside; cell.min = car_min; cell.wall = wall();
    if (known(F_SOC)) cell.soc = (int)val[F_SOC];
}
static void cell_save(void) {
    char line[80];
    if (cell.on) write_file(data_dir, "cell.txt", line, sprintf(line, "%.2f %.1f %d %.0f %d\n", cell.temp, cell.outside, cell.min, cell.wall, cell.soc), 1);
}
static void cell_load(void) {
    FILE *f = fopen(path(data_dir, "cell.txt"), "rb");
    int good = f && fscanf(f, "%lf %lf %d %lf %d", &cell.temp, &cell.outside, &cell.min, &cell.wall, &cell.soc) == 5
        && cell.temp >= -40 && cell.temp <= 60 && cell.outside >= -40 && cell.outside <= 60 && cell.wall >= 0 && cell.soc >= 0 && cell.soc <= 100;
    if (f) fclose(f);
    if (!good) { memset(&cell, 0, sizeof cell); cell.outside = -99; }
}
