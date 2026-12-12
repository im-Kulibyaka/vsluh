package ru.irbis.remote

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** Подбор пульта: тест-кнопка, склейка одинаковых кодов, частые бренды, разделы алфавита. */
class LibTest {
    private fun p(n: String, c: String) = Lib.Button.Parsed(n, "NEC", "04", c)

    @Test
    fun testButtonPrefersPower() {
        val m = Lib.Model("X", listOf(p("Vol_up", "02"), p("Mute", "09"), p("POWER", "08")))
        assertEquals("POWER", Lib.testButton(m)?.name)
        val ac = Lib.Model("AC", listOf(p("Cool_hi", "01"), p("Off", "02")))
        assertEquals("Off", Lib.testButton(ac)?.name)
    }

    @Test
    fun candidatesGroupSameCodeAndSortByFrequency() {
        val a = Lib.Model("A", listOf(p("Power", "08")))
        val b = Lib.Model("B", listOf(p("Power", "10")))
        val c = Lib.Model("C", listOf(p("Power", "10"), p("Mute", "11")))
        val cands = Lib.candidates(listOf(a, b, c))
        assertEquals(2, cands.size)
        assertEquals(2, cands[0].models.size)          // код 10 встречается чаще — первым
        assertEquals("C", cands[0].best.name)          // показываем самую полную модель
    }

    @Test
    fun popularAndLetters() {
        val brands = listOf("Akai", "LG", "Samsung", "Xiaomi", "3M")
        assertEquals(listOf("Samsung", "LG", "Xiaomi", "Akai"), Lib.popular(brands))
        assertEquals("#", Lib.letter("3M"))
        assertEquals("S", Lib.letter("samsung"))
        assertTrue(Lib.kinds(listOf("TVs", "_Converted_", "Foo_Bar")).none { it.cat == "_Converted_" })
        assertEquals("ТВ", Lib.kinds(listOf("Fans", "TVs"))[0].ru)
    }
}
