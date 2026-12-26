import {Outcome} from "../../../../tink/core/Outcome.js"
import {Register} from "../../../../genes/Register.js"

/**
 * Binds the product cloud service to the two admitted RPC handler signatures.
 *
 * The service owns account and archive policy. This module owns only the small
 * transport result conversion and the request cancellation view.
 */
export function createGameCarryCloudHandlers(service) {
	const cancellationFor = function (signal) {
		return function () {
			const present = signal ?? null;
			if (present != null) {
				return present.aborted;
			} else {
				return false;
			};
		};
	};
	return {"catalog": function (options) {
		const cancellation = cancellationFor(options.signal);
		return service.catalog(options.ctx.principal, options.input, cancellation).then(function (result) {
			switch (result._hx_index) {
				case 0:
					const value = result.value;
					return Outcome.Success(value);
					break
				case 1:
					const error = result.error;
					return Outcome.Failure(error);
					break
				case 2:
					throw new Error("The cloud call was cancelled.");
					break
			};
		});
	}, "deleteArchive": function (options) {
		const cancellation = cancellationFor(options.signal);
		return service.deleteArchive(options.ctx.principal, options.ctx.requestId, options.input, cancellation).then(function (result) {
			switch (result._hx_index) {
				case 0:
					const value = result.value;
					return Outcome.Success(value);
					break
				case 1:
					const error = result.error;
					return Outcome.Failure(error);
					break
				case 2:
					throw new Error("The cloud call was cancelled.");
					break
			};
		});
	}};
}
//# sourceMappingURL=GameCarryCloudHandlers.js.map
