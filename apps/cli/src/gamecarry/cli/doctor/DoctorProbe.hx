package gamecarry.cli.doctor;

import gamecarry.cli.doctor.DoctorTypes.DoctorProbeSnapshot;

/** Effectful platform facts are isolated behind this injectable boundary. */
interface DoctorProbe {
  function inspect():DoctorProbeSnapshot;
}
