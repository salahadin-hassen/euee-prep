import { AddPaper } from "./add-paper";

export const metadata = { title: "Add or correct a paper" };

export default function Add() {
  return (
    <>
      <section>
        <h1>Add or correct a paper</h1>
        <p>Give the paper&apos;s .json file with its pictures, or drop its whole folder. You see what would change before students get anything.</p>
      </section>
      <AddPaper />
    </>
  );
}
