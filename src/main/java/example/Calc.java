package example;

public class Calc {
    public static int covered(String s) {
        return s.length();
    }

    public static int notCovered(int a) {
        if (a > 1) {
            return a * 2;
        }
        return a + 1;
    }
}
