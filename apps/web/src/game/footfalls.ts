/** Counts someone's steps, by how high up they are: every time they come down is one. */
export class Footfalls {
  /** How many there have been. */
  count = 0;
  private height = 0;
  private falling = false;

  update(height: number) {
    if (this.falling && (height === 0 || height > this.height)) {
      this.count++;
      this.falling = false;
    } else if (height !== this.height) this.falling = height < this.height;
    this.height = height;
  }
}
