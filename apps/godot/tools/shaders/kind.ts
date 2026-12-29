/** One bit for each kind of picture that programs are drawn into in other ways: drawn as big as it's shown or not, on phones or not. */
export const kindOf = (isScaled: boolean, isPhone: boolean) => 1 << (Number(isScaled) + Number(isPhone) * 2);
